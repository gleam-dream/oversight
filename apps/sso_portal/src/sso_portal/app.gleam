//// Wiring: `hellhound/testing`'s provider, the billing API, Postgres, Hellhound
//// with its records in Postgres, the billing http_gun client, telemetry and
//// the portal itself.

import envoy
import gleam/erlang/atom
import gleam/erlang/process
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import hellhound
import hellhound/config
import hellhound/store.{type Store}
import hellhound/testing.{type Provider}
import http_gun
import http_gun/config as gun_config
import http_gun/destination
import pog
import sso_portal/billing_api.{type BillingApi}
import sso_portal/hellhound_records
import sso_portal/keys
import sso_portal/server.{type Server}
import sso_portal/session_store
import sso_portal/telemetry.{type Telemetry}
import sso_portal/web
import wisp

/// The audience the provider puts in access tokens and the billing API
/// requires.
const billing_audience = "https://billing.test"

/// The table of Hellhound's sealed custody and login records.
const records_table = "hellhound_records"

pub type Options {
  Options(
    provider: testing.ProviderOptions,
    /// Who the test provider signs in.
    subject: String,
    /// `None` keeps Hellhound's default (5 s).
    clock_tolerance: Option(Duration),
    /// `None` keeps Hellhound's default (30 s).
    refresh_margin: Option(Duration),
    print_telemetry: Bool,
  )
}

pub fn default_options() -> Options {
  Options(
    provider: testing.provider_options()
      |> testing.with_access_token_audiences([billing_audience]),
    subject: "user-42",
    clock_tolerance: None,
    refresh_margin: None,
    print_telemetry: False,
  )
}

pub type App {
  App(
    options: Options,
    provider: Provider,
    billing_api: BillingApi,
    telemetry: Telemetry,
    db: pog.Connection,
    /// The pool's supervisor, stopped with the app.
    db_pool: process.Pid,
    /// Hellhound's records in Postgres, and the key that seals them. Both
    /// outlive a Hellhound client.
    records: Store,
    sealing_key: config.SealingKey,
    hellhound: hellhound.Client,
    billing_client: http_gun.Client,
    portal: Server,
    portal_url: String,
    secret_key_base: String,
  )
}

/// Start everything. The sealing key and the cookie secret come from the
/// environment (`sso_portal/keys`); without valid ones nothing starts.
pub fn start(options: Options) -> Result(App, String) {
  use keys <- result.try(
    keys.from_environment() |> result.map_error(keys.describe),
  )
  use telemetry <- result.try(telemetry.start(options.print_telemetry))
  // A failed step stops what the steps before it started.
  let undo = fn() { telemetry.stop(telemetry) }
  use provider <- result.try(
    options.provider
    |> testing.with_login(testing.SignIn(options.subject))
    |> testing.start_provider
    |> result.replace_error("test provider did not start")
    |> undoing(undo),
  )
  let undo = fn() {
    testing.stop_provider(provider)
    undo()
  }
  use #(db, db_pool) <- result.try(connect_database() |> undoing(undo))
  let undo = fn() {
    stop_database(db_pool)
    undo()
  }
  let records = hellhound_records.new(db, records_table)
  let sealing_key = keys.sealing_key
  use billing_api <- result.try(
    start_billing_api(options, provider) |> undoing(undo),
  )
  let undo = fn() {
    billing_api.stop(billing_api)
    hellhound.stop(billing_api.hellhound)
    undo()
  }
  // The portal binds first, so its address is the port the operating system
  // gave it and holds until `stop`. Hellhound's `redirect_uri` names that
  // address; until Hellhound is up the portal answers 503.
  use portal <- result.try(
    server.start(starting, keys.secret_key_base, None) |> undoing(undo),
  )
  let undo = fn() {
    server.stop(portal)
    undo()
  }
  let portal_url = "http://127.0.0.1:" <> int.to_string(portal.port)
  use hellhound <- result.try(
    start_hellhound(options, provider, records, sealing_key, portal_url)
    |> undoing(undo),
  )
  let undo = fn() {
    hellhound.stop(hellhound)
    undo()
  }
  use billing_client <- result.try(
    start_billing_client(telemetry) |> undoing(undo),
  )
  let app =
    App(
      options:,
      provider:,
      billing_api:,
      telemetry:,
      db:,
      db_pool:,
      records:,
      sealing_key:,
      hellhound:,
      billing_client:,
      portal:,
      portal_url:,
      secret_key_base: keys.secret_key_base,
    )
  serve_portal(app)
  Ok(app)
}

pub fn stop(app: App) -> Nil {
  server.stop(app.portal)
  hellhound.stop(app.hellhound)
  http_gun.stop(app.billing_client)
  billing_api.stop(app.billing_api)
  hellhound.stop(app.billing_api.hellhound)
  testing.stop_provider(app.provider)
  stop_database(app.db_pool)
  telemetry.stop(app.telemetry)
}

/// Restart Hellhound (a deploy, or a node crash): a new client over the same
/// Postgres records and sealing key. Its processes start empty; custody
/// comes back from the table. The portal keeps its listener and address and
/// answers 503 while Hellhound restarts.
pub fn restart_hellhound(app: App) -> Result(App, String) {
  server.serve(app.portal, starting)
  hellhound.stop(app.hellhound)
  use hellhound <- result.try(start_hellhound(
    app.options,
    app.provider,
    app.records,
    app.sealing_key,
    app.portal_url,
  ))
  let app = App(..app, hellhound:)
  serve_portal(app)
  Ok(app)
}

/// What the portal's routes need from the running system.
pub fn context(app: App) -> web.Context {
  web.Context(
    hellhound: app.hellhound,
    db: app.db,
    billing: app.billing_client,
    billing_url: app.billing_api.base_url,
    telemetry: app.telemetry,
    public_origin: app.portal_url,
  )
}

fn serve_portal(app: App) -> Nil {
  let context = context(app)
  server.serve(app.portal, web.handle(_, context))
}

/// What the portal answers before Hellhound is up.
fn starting(_request: wisp.Request) -> wisp.Response {
  wisp.response(503)
}

fn start_hellhound(
  options: Options,
  provider: Provider,
  records: Store,
  sealing_key: config.SealingKey,
  portal_url: String,
) -> Result(hellhound.Client, String) {
  let configuration =
    testing.config(provider, portal_url <> "/callback")
    |> config.with_scopes(["email"])
    |> config.with_custody_store(records)
    |> config.with_sealing_key(sealing_key)
  let configuration = case options.clock_tolerance {
    Some(tolerance) -> config.with_clock_tolerance(configuration, tolerance)
    None -> configuration
  }
  let configuration = case options.refresh_margin {
    Some(margin) -> config.with_refresh_margin(configuration, margin)
    None -> configuration
  }
  use client <- result.try(
    hellhound.new(configuration)
    |> result.map_error(fn(e) {
      "hellhound: " <> hellhound.describe_start_error(e)
    }),
  )
  hellhound.start(client)
  |> result.map(fn(_) { client })
  |> result.map_error(fn(e) {
    "hellhound: " <> hellhound.describe_start_error(e)
  })
}

/// The billing API validates tokens as a resource server of the provider.
fn start_billing_api(
  options: Options,
  provider: Provider,
) -> Result(BillingApi, String) {
  let configuration =
    config.resource_server(issuer: testing.issuer(provider))
    |> testing.trusting(provider)
  // The billing API lives with the same provider clock.
  let configuration = case options.clock_tolerance {
    Some(tolerance) -> config.with_clock_tolerance(configuration, tolerance)
    None -> configuration
  }
  use client <- result.try(
    configuration
    |> hellhound.new
    |> result.map_error(fn(e) {
      "billing: " <> hellhound.describe_start_error(e)
    }),
  )
  use _ <- result.try(
    hellhound.start(client)
    |> result.map_error(fn(e) {
      "billing: " <> hellhound.describe_start_error(e)
    }),
  )
  billing_api.start(client, audience: billing_audience)
}

/// The billing API's own http_gun client. Hellhound cannot share it (Hellhound
/// builds a private client from its own policy), and should not: this one
/// allows plain-HTTP loopback and reports to the app's Sinal forwarder.
fn start_billing_client(
  telemetry: Telemetry,
) -> Result(http_gun.Client, String) {
  gun_config.default()
  |> gun_config.with_connect_timeout(duration.seconds(1))
  |> gun_config.with_observations(telemetry.forwarder(telemetry))
  |> gun_config.with_destination(destination.loopback_only())
  |> http_gun.start
  |> result.map(http_gun.with_timeout(_, duration.seconds(5)))
  |> result.map_error(fn(failure) {
    "billing client: " <> http_gun.describe_start_error(failure)
  })
}

/// A pool on `DATABASE_URL` with the portal's tables migrated, and the
/// pool's supervisor for `stop_database`.
pub fn connect_database() -> Result(#(pog.Connection, process.Pid), String) {
  use url <- result.try(
    envoy.get("DATABASE_URL")
    |> result.replace_error("DATABASE_URL is not set (use with-postgres.sh)"),
  )
  use cfg <- result.try(
    pog.url_config(process.new_name("sso_portal_db"), url)
    |> result.replace_error("DATABASE_URL is not a postgres URL"),
  )
  use started <- result.try(
    cfg
    |> pog.pool_size(4)
    |> pog.start
    |> result.map_error(fn(e) { "postgres: " <> string.inspect(e) }),
  )
  let db = started.data
  let migrated = {
    use _ <- result.try(
      session_store.migrate(db)
      |> result.map_error(fn(e) { "migrate: " <> string.inspect(e) }),
    )
    hellhound_records.migrate(db, records_table)
    |> result.map_error(fn(e) { "migrate: " <> string.inspect(e) })
  }
  case migrated {
    Ok(_) -> Ok(#(db, started.pid))
    Error(reason) -> {
      stop_database(started.pid)
      Error(reason)
    }
  }
}

/// Close a pool `connect_database` started, without taking the caller down
/// with it, and wait until its connections are gone.
pub fn stop_database(pool: process.Pid) -> Nil {
  let monitor = process.monitor(pool)
  process.unlink(pool)
  exit(pool, atom.create("shutdown"))
  let _ =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(5000)
  Nil
}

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

@external(erlang, "erlang", "exit")
fn exit(pid: process.Pid, reason: atom.Atom) -> Bool
