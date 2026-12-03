import envoy
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/http
import gleam/http/request
import gleam/http/response
import gleam/httpc
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/duration
import gleeunit
import grind
import grind/job
import hellhound
import hellhound/testing
import relay/client as mcp
import relay/http as mcp_http
import relay/subscriptions
import secure_mcp/app
import secure_mcp/client
import secure_mcp/reports.{ReportRequest, ReportStatus, StatusRequest}
import secure_mcp/telemetry
import secure_mcp/tools
import sinal
import sinal/correlation

pub fn main() -> Nil {
  gleeunit.main()
}

fn with_app(run: fn(app.Running) -> a) -> a {
  with_app_options(fn(options) { options }, run)
}

fn with_app_options(
  change: fn(app.Options) -> app.Options,
  run: fn(app.Running) -> a,
) -> a {
  let assert Ok(url) = envoy.get("DATABASE_URL")
  let assert Ok(running) = app.start(change(app.options(url)))
  let result = run(running)
  app.stop(running)
  result
}

/// A start that fails after the listener bound leaves no listener behind.
pub fn a_failed_start_stops_what_it_started_test() {
  let before = listening_sockets()
  // Grind refuses this database URL, after the listener and provider start.
  let assert Error(_) = app.start(app.options("not a database url"))
  assert listening_sockets() == before
}

@external(erlang, "secure_mcp_test_ffi", "listening_sockets")
fn listening_sockets() -> Int

fn sign_in(running: app.Running, user: String) -> client.SignedIn {
  let assert Ok(signed_in) =
    client.sign_in(running.base_url, trust(running), user)
  signed_in
}

fn trust(running: app.Running) -> BitArray {
  testing.trust_anchor_der(running.provider)
}

fn connect(running: app.Running, token: String) -> mcp.Client {
  let assert Ok(peer) = client.connect(running.mcp_url, Some(token), [])
  peer
}

fn generate(peer: mcp.Client, period: String) -> Int {
  let assert Ok(mcp.Succeeded(submitted, _)) =
    mcp.call(
      peer,
      tools.generate_definition(),
      ReportRequest(title: "Revenue", period:),
    )
  submitted.job_id
}

fn status(peer: mcp.Client, job_id: Int) {
  mcp.call(peer, tools.status_definition(), StatusRequest(job_id))
}

/// Waits in Grind, not over MCP, until the job leaves its pending states.
fn await_job(
  running: app.Running,
  job_id: Int,
) -> grind.Outcome(reports.Report, String) {
  let assert Ok(handle) =
    grind.bind(running.jobs, running.report_worker, job_id)
  let assert Ok(outcome) =
    grind.await(running.jobs, handle, within: duration.seconds(10))
  outcome
}

/// The job's `report_status` once it has finished.
fn await_status(
  running: app.Running,
  peer: mcp.Client,
  job_id: Int,
) -> reports.ReportStatus {
  let _ = await_job(running, job_id)
  let assert Ok(mcp.Succeeded(report_status, _)) = status(peer, job_id)
  report_status
}

/// The refusal of a `server/discover` with this token (or none).
fn refusal(running: app.Running, token: option.Option(String)) -> mcp.Reason {
  mcp.reason(refused(running, token))
}

/// The whole failure, for tests that read its correlation.
fn refused(running: app.Running, token: option.Option(String)) -> mcp.Error {
  let assert Ok(peer) = client.connect(running.mcp_url, token, [])
  let assert Error(error) = mcp.discover(peer)
  mcp.close(peer)
  error
}

fn minted(running: app.Running) -> testing.TokenSpec {
  testing.access_token("alice")
  |> testing.with_audiences([running.mcp_url])
  |> testing.with_scopes(["reports"])
}

// --- Common path ---------------------------------------------------------------

/// Browser login through Hellhound, then tool -> Grind job -> result, as the
/// signed-in user, through Relay's own client with a bearer header.
pub fn report_round_trip_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  assert alice.subject == "alice"
  assert alice.mcp_url == running.mcp_url
  let peer = connect(running, alice.access_token)

  let assert Ok(listing) = mcp.list_tools(peer)
  assert list.map(listing, fn(d) { d.name })
    == ["generate_report", "report_status"]

  let job_id = generate(peer, "2026-Q3")
  let report_status = await_status(running, peer, job_id)
  mcp.close(peer)
  assert report_status.state == "succeeded"
  // The handler took the owner from the authenticated principal.
  let assert Some(report) = report_status.report
  assert report.summary == "REVENUE for 2026-Q3: 42 rows, prepared for alice"
}

/// A business failure in the worker reaches the MCP client as a state.
pub fn failed_report_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  let peer = connect(running, alice.access_token)
  let job_id = generate(peer, "never")
  // The typed outcome carries the worker's own error, and the retry policy
  // that declined another attempt.
  assert await_job(running, job_id)
    == grind.Failed(
      grind.Business("no data for period"),
      option.Some(job.RetryDeclined),
      "worker returned an application error",
    )
  let report_status = await_status(running, peer, job_id)
  mcp.close(peer)
  assert report_status
    == ReportStatus(job_id, "failed: no data for period", None)
}

/// The job's input codec is stricter than the tool's: Grind refuses a report
/// without a title at `submit`, and the caller reads why.
pub fn invalid_report_is_refused_at_submit_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  let peer = connect(running, alice.access_token)
  let assert Ok(mcp.ToolFailed(content, _)) =
    mcp.call(
      peer,
      tools.generate_definition(),
      ReportRequest(title: "", period: "Q1"),
    )
  mcp.close(peer)
  assert client.text(content)
    == "The report was refused: $[\"title\"]: must not be empty"
}

// --- Browser token hand-off -----------------------------------------------------

/// A GET would put the bearer token where URLs and their responses end up:
/// history, proxy and access logs. The token is only answered to a POST.
pub fn token_hand_off_refuses_get_test() {
  use running <- with_app
  let assert Ok(browser) =
    client.log_in(running.base_url, trust(running), "alice")
  let assert Ok(me) = client.send(browser, http.Get, "/me")
  assert me.status == 200
  assert string.contains(me.body, "<form method=\"post\" action=\"/me/token\">")
  let assert Ok(page) = client.send(browser, http.Get, "/me/token")
  assert page.status == 405
  assert response.get_header(page, "allow") == Ok("POST")
  assert !string.contains(page.body, "access_token")
}

/// The POST needs the signed same-site session cookie, and its answer is
/// never stored.
pub fn token_hand_off_needs_the_session_test() {
  use running <- with_app
  let assert Ok(browser) =
    client.log_in(running.base_url, trust(running), "alice")
  let anonymous = client.Browser(..browser, cookies: [])
  let assert Ok(refused) = client.send(anonymous, http.Post, "/me/token")
  assert refused.status == 401
  assert !string.contains(refused.body, "access_token")

  let assert Ok(page) = client.send(browser, http.Post, "/me/token")
  assert page.status == 200
  assert response.get_header(page, "cache-control") == Ok("no-store")
  let assert Ok(subject) =
    json.parse(page.body, decode.at(["subject"], decode.string))
  assert subject == "alice"
}

/// The scripted browser verifies TLS: a provider whose certificate does not
/// chain to the root it trusts is refused before any sign-in.
pub fn browser_refuses_an_untrusted_provider_test() {
  use running <- with_app
  let assert Ok(stranger) = testing.start_provider(testing.provider_options())
  let foreign_root = testing.trust_anchor_der(stranger)
  testing.stop_provider(stranger)
  let assert Error(reason) =
    client.log_in(running.base_url, foreign_root, "alice")
  assert string.starts_with(
    reason,
    "GET " <> testing.issuer(running.provider) <> "/authorize",
  )
}

/// The client secret registered with the scripted provider is configured or
/// random per boot, never a literal in source.
pub fn client_secret_is_configured_or_random_test() {
  assert app.client_secret(Ok("configured-secret")) == "configured-secret"
  let first = app.client_secret(Error(Nil))
  let second = app.client_secret(Error(Nil))
  assert first != second
  assert string.length(first) >= 32
}

// --- Failure paths -------------------------------------------------------------

/// No token: Relay's client reads a typed 401 whose RFC 6750 challenge (no
/// error code) points at the RFC 9728 metadata, which Relay serves.
pub fn no_token_test() {
  use running <- with_app
  let metadata_url =
    running.base_url <> "/.well-known/oauth-protected-resource/mcp"
  assert refusal(running, None)
    == mcp.HttpStatus(
      401,
      Some("Bearer resource_metadata=\"" <> metadata_url <> "\""),
    )

  let assert Ok(req) = request.to(metadata_url)
  let assert Ok(resp) = httpc.send(req)
  let decoder = {
    use resource <- decode.field("resource", decode.string)
    use servers <- decode.field(
      "authorization_servers",
      decode.list(decode.string),
    )
    use scopes <- decode.field("scopes_supported", decode.list(decode.string))
    decode.success(#(resource, servers, scopes))
  }
  assert json.parse(resp.body, decoder)
    == Ok(#(running.mcp_url, [testing.issuer(running.provider)], ["reports"]))
}

/// A token whose audience is another resource is valid but not for this
/// server: the JWT verifier maps Hellhound's `WrongAudience` to Relay's
/// `IssuedForAnotherResource`, so the challenge names the precise cause.
pub fn token_for_another_audience_test() {
  use running <- with_app
  let token =
    testing.issue_access_token(
      running.provider,
      minted(running)
        |> testing.with_audiences(["https://reports.other.example/mcp"]),
    )
  let assert mcp.HttpStatus(401, Some(challenge)) =
    refusal(running, Some(token))
  assert string.starts_with(
    challenge,
    "Bearer error=\"invalid_token\", error_description=\"The access token was issued for another resource\"",
  )
  assert string.contains(challenge, "resource_metadata=")
}

/// Users only see their own reports: another user's job id is "not found".
pub fn other_users_job_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  let bob = sign_in(running, "bob")
  let alice_peer = connect(running, alice.access_token)
  let bob_peer = connect(running, bob.access_token)
  let job_id = generate(alice_peer, "2026-Q2")
  let assert Ok(mcp.ToolFailed(content, _)) = status(bob_peer, job_id)
  assert client.text(content) == "No such report job for this user."
  // The same message as a job id that does not exist.
  let assert Ok(mcp.ToolFailed(missing, _)) = status(bob_peer, 999_999_999)
  assert missing == content
  mcp.close(alice_peer)
  mcp.close(bob_peer)
}

/// Expired, unsigned, algorithm-confused, unknown-key, untyped and
/// foreign-issuer tokens: each 401 `invalid_token` with the metadata pointer.
pub fn rejected_jwt_tokens_test() {
  use running <- with_app
  let specs = [
    minted(running) |> testing.with_ttl(duration.seconds(-5)),
    minted(running) |> testing.forged(testing.UnsignedToken),
    minted(running) |> testing.forged(testing.HmacWithPublicKey),
    minted(running) |> testing.forged(testing.UnknownKey),
    minted(running) |> testing.with_token_type(None),
    minted(running) |> testing.with_issuer("https://issuer.other.example"),
  ]
  list.each(specs, fn(spec) {
    let token = testing.issue_access_token(running.provider, spec)
    let assert mcp.HttpStatus(401, Some(challenge)) =
      refusal(running, Some(token))
    assert string.starts_with(challenge, "Bearer error=\"invalid_token\"")
    assert string.contains(challenge, "resource_metadata=")
  })
}

/// The endpoint scope is enforced by Relay's `admit`: 403 insufficient_scope.
pub fn insufficient_scope_test() {
  use running <- with_app
  let token =
    testing.issue_access_token(
      running.provider,
      minted(running) |> testing.with_scopes(["profile"]),
    )
  let assert mcp.HttpStatus(403, Some(challenge)) =
    refusal(running, Some(token))
  assert string.starts_with(
    challenge,
    "Bearer error=\"insufficient_scope\", scope=\"reports\"",
  )
}

// --- Advanced configuration ----------------------------------------------------

/// Local JWT validation sends no request per token, and an RFC 9068 token
/// carries no revocation channel, so a token revoked at the provider stays
/// usable until `exp`. The provider itself does consider it revoked, which
/// introspection shows; `introspection_mode_test` covers refusal at once.
pub fn revoked_token_still_valid_locally_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  testing.revoke_access_token(running.provider, alice.access_token)
  let peer = connect(running, alice.access_token)
  let assert Ok(_) = mcp.discover(peer)
  mcp.close(peer)
  assert testing.requests(running.provider).introspections == 0
  // Revoked at the provider all the same.
  let assert Ok(hellhound.InactiveToken) =
    hellhound.introspect(running.hellhound, alice.access_token)
}

/// The introspection mode: revocation takes effect at once, and Relay's own
/// audience check names the wrong resource.
pub fn introspection_mode_test() {
  use running <- with_app_options(fn(options) {
    app.Options(..options, verification: app.Introspection)
  })
  let alice = sign_in(running, "alice")
  let peer = connect(running, alice.access_token)
  let job_id = generate(peer, "2026-Q4")
  assert await_status(running, peer, job_id).state == "succeeded"
  mcp.close(peer)

  let foreign =
    testing.issue_access_token(
      running.provider,
      minted(running) |> testing.with_audiences(["https://other.example/mcp"]),
    )
  let assert mcp.HttpStatus(401, Some(challenge)) =
    refusal(running, Some(foreign))
  assert string.contains(challenge, "issued for another resource")

  let expired =
    testing.issue_access_token(
      running.provider,
      minted(running) |> testing.with_ttl(duration.seconds(-5)),
    )
  let assert mcp.HttpStatus(401, _) = refusal(running, Some(expired))

  testing.revoke_access_token(running.provider, alice.access_token)
  let assert mcp.HttpStatus(401, Some(challenge)) =
    refusal(running, Some(alice.access_token))
  assert string.starts_with(challenge, "Bearer error=\"invalid_token\"")
  assert testing.requests(running.provider).introspections >= 4
}

/// `subscriptions/listen` streams server-sent events through the protected
/// mount: the endpoint is Relay's own streaming handler.
pub fn subscription_stream_through_protected_mount_test() {
  use running <- with_app
  let alice = sign_in(running, "alice")
  let peer = connect(running, alice.access_token)
  let assert Ok(subscription) =
    mcp.listen(peer, [subscriptions.ToolsListChanged])
  mcp_http.notify(running.mcp, subscriptions.ToolsListChanged)
  let assert Ok(Some(subscriptions.ToolsListChanged)) =
    mcp.next_notification(subscription, duration.seconds(2))
  mcp.close_subscription(subscription)
  mcp.close(peer)
}

/// One `/mcp` request followed across packages through Sinal with no app
/// event: Relay's admission and invocation events and Grind's job events
/// carry the same correlation.
pub fn telemetry_correlation_test() {
  let assert Ok(collector) = telemetry.start()
  let #(job_id, lines) = {
    use running <- with_app
    let alice = sign_in(running, "alice")
    let peer = connect(running, alice.access_token)
    let job_id = generate(peer, "2026-Q1")
    let _ = await_status(running, peer, job_id)
    mcp.close(peer)
    process.sleep(100)
    #(job_id, telemetry.lines(collector))
  }
  telemetry.stop(collector)
  let job = "job=" <> string.inspect(job_id)
  let grind_lines = fn(event) {
    list.filter(lines, fn(l) {
      l.package == "grind"
      && l.event == event
      && string.starts_with(l.detail, job <> " ")
    })
  }
  let assert [admitted] = grind_lines("job.admitted")
  let assert Ok(request_id) = field(admitted.detail, "correlation")
  // Every Grind event of the job names the request that submitted it.
  let assert [claimed] = grind_lines("job.claimed")
  assert field(claimed.detail, "correlation") == Ok(request_id)
  let assert [acknowledged] = grind_lines("job.acknowledged")
  assert field(acknowledged.detail, "correlation") == Ok(request_id)
  // Relay's events for that request carry the same correlation.
  let relay_events =
    list.filter(lines, fn(l) {
      l.package == "relay" && field(l.detail, "correlation") == Ok(request_id)
    })
    |> list.map(fn(l) { l.event })
  // The client mints a correlation per call and sends it, so its own
  // `client.call` joins the server's five events.
  assert list.sort(relay_events, string.compare)
    == [
      "authorization.decided",
      "client.call",
      "exchange.closed",
      "invocation.completed",
      "invocation.started",
      "request.admitted",
    ]
  assert list.any(lines, fn(l) {
    l.event == "invocation.started"
    && field(l.detail, "tool") == Ok("generate_report")
  })
  // Local validation sends nothing to the provider per request.
  assert !list.any(lines, fn(l) {
    l.package == "hellhound" && string.contains(l.detail, "/introspect")
  })
}

/// A refused call names its correlation: the client's error carries the one
/// the call was sent with, so the failure joins the server's rejection event.
pub fn refused_call_error_names_its_correlation_test() {
  let assert Ok(collector) = telemetry.start()
  let #(error, lines) = {
    use running <- with_app
    let error = refused(running, None)
    process.sleep(100)
    #(error, telemetry.lines(collector))
  }
  telemetry.stop(collector)
  let assert mcp.HttpStatus(401, _) = mcp.reason(error)
  let id = correlation.to_string(mcp.error_correlation(error))
  let relay_events =
    list.filter(lines, fn(l) {
      l.package == "relay" && field(l.detail, "correlation") == Ok(id)
    })
    |> list.map(fn(l) { l.event })
  // The client's own event and the server's rejection carry that value.
  assert list.contains(relay_events, "client.call")
  assert list.contains(relay_events, "authorization.decided")
}

/// The value after `key=` in a collector line's detail.
fn field(detail: String, key: String) -> Result(String, Nil) {
  string.split(detail, " ")
  |> list.find_map(fn(part) {
    case string.split_once(part, "=") {
      Ok(#(name, value)) if name == key -> Ok(value)
      _ -> Error(Nil)
    }
  })
}

/// The caller's `x-request-id` becomes the request's correlation when it is
/// a valid `Correlation`; an oversized one is replaced by a fresh
/// 32-character id instead of reaching telemetry.
pub fn request_id_header_correlation_test() {
  let assert Ok(collector) = telemetry.start()
  let lines = {
    use running <- with_app
    let alice = sign_in(running, "alice")
    let call = fn(request_id) {
      let assert Ok(peer) =
        client.connect(running.mcp_url, Some(alice.access_token), [
          #("x-request-id", request_id),
        ])
      let _ = generate(peer, "2026-Q2")
      mcp.close(peer)
    }
    call("trace-abc-123")
    call(string.repeat("x", 129))
    process.sleep(100)
    telemetry.lines(collector)
  }
  telemetry.stop(collector)
  let correlations =
    lines
    |> list.filter(fn(l) { l.event == "request.admitted" })
    |> list.filter_map(fn(l) { field(l.detail, "correlation") })
  assert list.contains(correlations, "trace-abc-123")
  // The job inherits it, so Grind's events carry the caller's request id.
  assert list.any(lines, fn(l) {
    l.event == "job.admitted"
    && field(l.detail, "correlation") == Ok("trace-abc-123")
  })
  assert !list.contains(correlations, string.repeat("x", 129))
  assert list.any(correlations, fn(c) { string.length(c) == 32 })
}

/// A Relay client's correlation reaches the server: with no `x-request-id`,
/// the server's authorization, admission, invocation and exchange events, the
/// client's own call event and the Grind job all carry the client's value.
pub fn client_correlation_reaches_server_test() {
  let assert Ok(collector) = telemetry.start()
  let lines = {
    use running <- with_app
    let alice = sign_in(running, "alice")
    let assert Ok(trace) = correlation.from_string("client-trace-7")
    let peer = mcp.with_correlation(connect(running, alice.access_token), trace)
    let job_id = generate(peer, "2026-Q1")
    let _ = await_job(running, job_id)
    mcp.close(peer)
    process.sleep(100)
    telemetry.lines(collector)
  }
  telemetry.stop(collector)
  let events =
    lines
    |> list.filter(fn(l) {
      field(l.detail, "correlation") == Ok("client-trace-7")
    })
    |> list.map(fn(l) { l.package <> " " <> l.event })
  // Grind's events arrive through its asynchronous forwarder, so compare as
  // a set.
  assert list.sort(events, string.compare)
    == [
      "grind job.acknowledged",
      "grind job.admitted",
      "grind job.claimed",
      "relay authorization.decided",
      "relay client.call",
      "relay exchange.closed",
      "relay invocation.completed",
      "relay invocation.started",
      "relay request.admitted",
    ]
}

/// Introspection mode joins the provider call to the MCP request: the
/// `/introspect` request carries the request's correlation.
pub fn introspection_joins_mcp_request_test() {
  let assert Ok(collector) = telemetry.start()
  let lines = {
    use running <- with_app_options(fn(options) {
      app.Options(..options, verification: app.Introspection)
    })
    let alice = sign_in(running, "alice")
    let assert Ok(trace) = correlation.from_string("introspect-trace-1")
    let peer = mcp.with_correlation(connect(running, alice.access_token), trace)
    let assert Ok(_) = mcp.discover(peer)
    mcp.close(peer)
    process.sleep(100)
    telemetry.lines(collector)
  }
  telemetry.stop(collector)
  let joined =
    list.filter(lines, fn(l) {
      field(l.detail, "correlation") == Ok("introspect-trace-1")
    })
  assert list.any(joined, fn(l) {
    l.package == "hellhound" && string.contains(l.detail, "/introspect")
  })
  assert list.any(joined, fn(l) {
    l.package == "relay" && l.event == "authorization.decided"
  })
}

/// How many events the Sinal subscriptions whose stable id starts with
/// `prefix` observe. Sinal 0.3 keeps subscriptions in its own table, so
/// native telemetry lists one bridge per event and none of these ids.
fn collector_handlers(prefix: String) -> Int {
  sinal.handlers()
  |> list.filter(fn(handler) {
    case handler.name {
      sinal.StableId(id) -> string.starts_with(id, prefix)
      sinal.Labelled(_) | sinal.Anonymous -> False
    }
  })
  |> list.flat_map(fn(handler) { handler.events })
  |> list.length
}

/// The collector's process owns its handlers: they record what the
/// application does while the collector runs, and once it stops they are
/// detached and the collector holds nothing.
pub fn telemetry_handlers_live_as_long_as_the_collector_test() {
  let assert Ok(collector) = telemetry.start()
  {
    use running <- with_app
    let _ = sign_in(running, "alice")
    Nil
  }
  assert telemetry.lines(collector) != []
  telemetry.stop(collector)
  // Sinal detaches them once it sees the collector's process exit.
  assert eventually(2000, fn() {
    collector_handlers("sinal/collector:secure_mcp_telemetry") == 0
  })
  assert telemetry.lines(collector) == []
}

fn eventually(within: Int, ready: fn() -> Bool) -> Bool {
  case ready() {
    True -> True
    False if within <= 0 -> False
    False -> {
      process.sleep(25)
      eventually(within - 25, ready)
    }
  }
}
