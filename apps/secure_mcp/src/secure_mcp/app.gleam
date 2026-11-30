//// Starts and stops the whole system: scripted provider, Hellhound clients,
//// Grind runtime, Relay endpoint and the one mist listener that serves both
//// the wisp routes and `/mcp`.

import envoy
import gleam/bit_array
import gleam/bytes_tree
import gleam/crypto
import gleam/erlang/process
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/int
import gleam/io
import gleam/option.{type Option}
import gleam/result
import gleam/string
import gleam/time/duration
import grind
import grind/queue
import hellhound
import hellhound/config
import hellhound/resource
import hellhound/testing
import mist
import pog
import relay/authorization
import relay/http as mcp_http
import relay/server
import secure_mcp/auth.{type Principal}
import secure_mcp/routed.{type Routed}
import secure_mcp/tools.{type ReportWorker}
import secure_mcp/web
import sinal/correlation.{type Correlation}
import wisp
import wisp/wisp_mist

pub const client_id = "secure-mcp"

/// Names the environment variable that holds the client secret registered
/// with the scripted provider and presented by Hellhound.
pub const client_secret_variable = "SECURE_MCP_CLIENT_SECRET"

/// The configured client secret, or 32 random bytes (base64url) when none is
/// configured. A secret never appears in source. The app starts the scripted
/// provider itself, so a secret generated at boot is registered there too.
pub fn client_secret(configured: Result(String, Nil)) -> String {
  case configured {
    Ok(secret) if secret != "" -> secret
    _ -> bit_array.base64_url_encode(crypto.strong_random_bytes(32), False)
  }
}

/// How `/mcp` verifies a bearer token.
pub type Verification {
  /// Local RFC 9068 validation with `hellhound/resource` (the default).
  LocalJwt
  /// RFC 7662 introspection with `hellhound.introspect`.
  Introspection
}

pub type Options {
  Options(
    database_url: String,
    /// How often Grind polls its queue.
    poll_interval: duration.Duration,
    /// Endpoint scope every MCP request must carry.
    required_scope: String,
    verification: Verification,
  )
}

pub fn options(database_url: String) -> Options {
  Options(
    database_url:,
    poll_interval: duration.milliseconds(50),
    required_scope: "reports",
    verification: LocalJwt,
  )
}

pub type Running {
  Running(
    provider: testing.Provider,
    hellhound: hellhound.Client,
    resource_server: hellhound.Client,
    jobs: grind.Grind,
    report_worker: ReportWorker,
    mcp: mcp_http.Handler(Principal),
    listener: process.Pid,
    routed: Routed(Request(mist.Connection), Response(mist.ResponseData)),
    base_url: String,
    mcp_url: String,
  )
}

pub fn start(options: Options) -> Result(Running, String) {
  // The listener binds first, so the app's address is the port the operating
  // system gave it and holds until `stop`. The token audience and Hellhound's
  // redirect URI name that address; until the routes exist it answers 503.
  use routed <- result.try(routed.start(unavailable))
  use #(listener, port) <- result.try(
    listen(routed.handler(routed)) |> undoing(fn() { routed.stop(routed) }),
  )
  // A failed step stops what the steps before it started.
  let undo = fn() {
    shutdown(listener)
    routed.stop(routed)
  }
  let base_url = "http://127.0.0.1:" <> int.to_string(port)
  let mcp_url = base_url <> "/mcp"
  let configured = envoy.get(client_secret_variable)
  case configured {
    Ok(secret) if secret != "" -> Nil
    _ ->
      io.println_error(
        client_secret_variable
        <> " is unset: using a random client secret generated at boot for the scripted provider.",
      )
  }
  use provider <- result.try(
    testing.provider_options()
    |> testing.with_client(client_id:, secret: client_secret(configured))
    |> testing.with_access_token_audiences([mcp_url])
    |> testing.start_provider
    |> result.map_error(fn(e) { "provider: " <> string.inspect(e) })
    |> undoing(undo),
  )
  let undo = fn() {
    testing.stop_provider(provider)
    undo()
  }
  let issuer = testing.issuer(provider)
  use hellhound_client <- result.try(
    start_hellhound(
      testing.config(provider, base_url <> "/auth/callback")
      |> config.with_scopes([options.required_scope]),
    )
    |> undoing(undo),
  )
  let undo = fn() {
    hellhound.stop(hellhound_client)
    undo()
  }
  use resource_server <- result.try(
    start_hellhound(
      config.resource_server(issuer:) |> testing.trusting(provider),
    )
    |> undoing(undo),
  )
  let undo = fn() {
    hellhound.stop(resource_server)
    undo()
  }
  let report_worker = tools.report_worker()
  use jobs <- result.try(start_jobs(options, report_worker) |> undoing(undo))
  let undo = fn() {
    let _ = grind.stop(jobs)
    undo()
  }
  let verifier = case options.verification {
    LocalJwt ->
      auth.jwt_verifier(resource.new(resource_server, audience: mcp_url))
    Introspection -> auth.introspection_verifier(hellhound_client)
  }
  use resource <- result.try(
    authorization.protected_resource(mcp_url)
    |> result.replace_error("invalid resource " <> mcp_url)
    |> undoing(undo),
  )
  use scope <- result.try(
    authorization.scope(options.required_scope)
    |> result.replace_error("empty scope")
    |> undoing(undo),
  )
  let protection =
    authorization.protection(resource, [scope])
    |> authorization.with_authorization_servers([issuer])
  use mcp <- result.try(
    server.new(tools.tools(jobs, report_worker))
    |> mcp_http.new_protected(verifier, protection, fn(_request, grant) {
      Ok(authorization.grant_principal(grant))
    })
    |> mcp_http.with_correlation(request_correlation)
    |> mcp_http.handler
    |> result.map_error(mcp_http.describe_start_error)
    |> undoing(undo),
  )
  let context = web.Context(hellhound: hellhound_client, mcp_url:)
  let browser =
    wisp_mist.handler(web.handle(_, context), wisp.random_string(64))
  // Relay's mist handler streams (SSE, keepalives, cancellation on
  // disconnect); `mcp_http.handle` inside the wisp router would buffer.
  let endpoint = mcp_http.mist_handler(mcp)
  let metadata_path = authorization.metadata_path(protection)
  routed.install(routed, fn(req: Request(mist.Connection)) {
    case req.path == "/mcp" || req.path == metadata_path {
      True -> endpoint(req)
      False -> browser(req)
    }
  })
  Ok(Running(
    provider:,
    hellhound: hellhound_client,
    resource_server:,
    jobs:,
    report_worker:,
    mcp:,
    listener:,
    routed:,
    base_url:,
    mcp_url:,
  ))
}

/// Bind the app's listener on loopback at an OS-assigned port and return its
/// supervisor and that port.
fn listen(
  handler: fn(Request(mist.Connection)) -> Response(mist.ResponseData),
) -> Result(#(process.Pid, Int), String) {
  let bound = process.new_subject()
  use started <- result.try(
    handler
    |> mist.new
    |> mist.bind("127.0.0.1")
    |> mist.port(0)
    |> mist.after_start(fn(port, _, _) { process.send(bound, port) })
    |> mist.start
    |> result.map_error(fn(e) { "app listener: " <> string.inspect(e) }),
  )
  use port <- result.try(
    process.receive(bound, 5000)
    |> result.replace_error("app listener did not report its port"),
  )
  Ok(#(started.pid, port))
}

fn unavailable(_req: Request(mist.Connection)) -> Response(mist.ResponseData) {
  response.new(503) |> response.set_body(mist.Bytes(bytes_tree.new()))
}

fn start_hellhound(
  configuration: config.Config,
) -> Result(hellhound.Client, String) {
  use client <- result.try(
    hellhound.new(configuration)
    |> result.map_error(hellhound.describe_start_error),
  )
  hellhound.start(client)
  |> result.map(fn(_) { client })
  |> result.map_error(hellhound.describe_start_error)
}

/// The caller's `x-request-id` when it is a valid correlation (1 to 128
/// bytes). The header is untrusted input, so it is validated where it enters
/// the app. Otherwise Relay falls back to the client's `x-correlation-id`
/// (what `relay/client.with_correlation` sends), then to a fresh value.
fn request_correlation(req: Request(BitArray)) -> Option(Correlation) {
  request.get_header(req, "x-request-id")
  |> result.try(fn(value) {
    correlation.from_string(value) |> result.replace_error(Nil)
  })
  |> option.from_result
}

fn start_jobs(
  options: Options,
  report_worker: ReportWorker,
) -> Result(grind.Grind, String) {
  use pool <- result.try(
    pog.url_config(process.new_name("secure_mcp_pool"), options.database_url)
    |> result.replace_error("grind: DATABASE_URL is not a postgres url"),
  )
  let config =
    grind.new(pool)
    |> grind.with_startup_migration
    |> grind.with_worker(report_worker)
    |> grind.with_queue(
      queue.new(tools.queue) |> queue.with_poll_interval(options.poll_interval),
    )
  grind.start(config, process.new_name("secure_mcp_jobs"))
  |> result.map_error(fn(error) {
    "grind start: " <> grind.describe_start_error(error)
  })
}

/// Stops everything in reverse order. Grind drains its running jobs first.
pub fn stop(running: Running) -> Nil {
  shutdown(running.listener)
  routed.stop(running.routed)
  mcp_http.stop(running.mcp)
  let _ = grind.stop(running.jobs)
  hellhound.stop(running.resource_server)
  hellhound.stop(running.hellhound)
  testing.stop_provider(running.provider)
}

@external(erlang, "secure_mcp_ffi", "shutdown")
fn shutdown(pid: process.Pid) -> Nil

/// `result`, after running `undo` when it is an error.
fn undoing(result: Result(a, String), undo: fn() -> Nil) -> Result(a, String) {
  case result {
    Ok(_) -> result
    Error(_) -> {
      undo()
      result
    }
  }
}
