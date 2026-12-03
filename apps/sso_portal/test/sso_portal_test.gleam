import envoy
import gleam/bit_array
import gleam/crypto
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/http
import gleam/http/request
import gleam/http/response
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/duration
import gleam/time/timestamp
import gleam/uri
import gleeunit
import hellhound
import hellhound/config
import hellhound/store
import hellhound/testing
import pog
import sinal
import sso_portal/app.{type App}
import sso_portal/billing_api
import sso_portal/browser.{type Browser}
import sso_portal/hellhound_records
import sso_portal/keys
import sso_portal/server
import sso_portal/session_store
import sso_portal/telemetry
import sso_portal/web
import wisp
import wisp/simulate

pub fn main() -> Nil {
  // The keys a deployment configures; every portal in this run uses them.
  envoy.set(sealing_key_variable, test_sealing_key)
  envoy.set(secret_key_base_variable, test_secret_key_base)
  gleeunit.main()
}

const sealing_key_variable = "SSO_PORTAL_SEALING_KEY"

const secret_key_base_variable = "SSO_PORTAL_SECRET_KEY_BASE"

/// 32 bytes, hex-encoded.
const test_sealing_key =
  "6f1c2a9e4b7d03581f6e2c9a7b4d1e08c3a5f7092e4b6d81c0f3a5e7d9b2c4a6"

/// 64 characters, wisp's minimum.
const test_secret_key_base =
  "portal-test-secret-key-base-0123456789abcdef0123456789abcdef0123"

// --- Harness ----------------------------------------------------------------

/// Options with a subject unique to the test, so row counts are per test.
fn options() -> app.Options {
  let defaults = app.default_options()
  app.Options(
    ..defaults,
    subject: "user-" <> int.to_string(int.random(1_000_000_000)),
  )
}

/// Options with the provider's behaviour changed.
fn provider(
  options: app.Options,
  change: fn(testing.ProviderOptions) -> testing.ProviderOptions,
) -> app.Options {
  app.Options(..options, provider: change(options.provider))
}

fn with_app(options: app.Options, run: fn(App, Browser) -> Nil) -> Nil {
  let assert Ok(portal) = app.start(options)
  let b = browser.new(testing.trust_anchor_der(portal.provider))
  run(portal, b)
  browser.close(b)
  app.stop(portal)
}

fn sign_in(portal: App, b: Browser) -> Browser {
  let assert Ok(#(b, page)) =
    browser.visit(b, portal.portal_url <> "/dashboard")
  assert page.status == 200
  assert string.contains(page.body, "INV-1001")
  b
}

fn rows(portal: App) -> Int {
  let assert Ok(n) = session_store.count(portal.db, portal.options.subject)
  n
}

// --- Common path -------------------------------------------------------------

pub fn login_dashboard_logout_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  assert rows(portal) == 1
  assert testing.requests(portal.provider).code_grants == 1
  assert testing.requests(portal.provider).active_refresh_tokens == 1

  let assert Ok(#(b, page)) = browser.post(b, portal.portal_url <> "/logout")
  // RP-initiated logout lands on the provider's end-session endpoint.
  assert string.starts_with(
    page.url,
    testing.issuer(portal.provider) <> "/logout",
  )
  let requests = testing.requests(portal.provider)
  assert requests.end_sessions == 1
  // RFC 7009: logout revoked the refresh token at the provider.
  assert requests.revocations == 1
  assert requests.active_refresh_tokens == 0
  assert rows(portal) == 0

  let assert Ok(#(_, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
}

/// The post-logout redirect comes from the portal's configured origin, never
/// from the request: a forged `Host` cannot send the user elsewhere.
pub fn logout_redirect_ignores_a_forged_host_test() {
  use portal, b <- with_app(options())
  let _ = sign_in(portal, b)
  let forged =
    simulate.request(http.Post, "/logout")
    |> simulate.header("host", "attacker.example")
    |> simulate.cookie("portal_session", portal_session_id(portal), wisp.Signed)
  let response =
    web.handle(
      request.Request(..forged, host: "attacker.example"),
      app.context(portal),
    )
  let assert Ok(location) = response.get_header(response, "location")
  assert string.starts_with(
    location,
    testing.issuer(portal.provider) <> "/logout",
  )
  let assert Ok(provider_logout) = uri.parse(location)
  let assert Some(query) = provider_logout.query
  let assert Ok(parameters) = uri.parse_query(query)
  assert list.key_find(parameters, "post_logout_redirect_uri")
    == Ok(portal.portal_url <> "/signed-out")
  assert !string.contains(location, "attacker.example")
}

/// The session row carries the cookie's lifetime and the server enforces it:
/// a captured cookie stops working when the row expires, and expired rows
/// are swept.
pub fn a_session_past_its_lifetime_is_refused_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  let assert Ok(pog.Returned(rows: [lifetime], ..)) =
    pog.query(
      "select extract(epoch from expires_at - created_at)::int
       from portal_sessions where subject = $1",
    )
    |> pog.parameter(pog.text(portal.options.subject))
    |> pog.returning(decode.at([0], decode.int))
    |> pog.execute(portal.db)
  assert lifetime == 3600
  let assert Ok(_) =
    pog.query(
      "update portal_sessions set expires_at = now() - interval '1 second'
       where subject = $1",
    )
    |> pog.parameter(pog.text(portal.options.subject))
    |> pog.execute(portal.db)

  // Another sign-in sweeps the expired row.
  let other = browser.new(testing.trust_anchor_der(portal.provider))
  let _ = sign_in(portal, other)
  browser.close(other)
  assert rows(portal) == 1

  // The expired cookie is anonymous again, and its row is not revived.
  let assert Ok(#(_, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
  assert rows(portal) == 1
}

fn portal_session_id(portal: App) -> String {
  let assert Ok(pog.Returned(rows: [id], ..)) =
    pog.query("select id from portal_sessions where subject = $1")
    |> pog.parameter(pog.text(portal.options.subject))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(portal.db)
  id
}

// --- Refresh -----------------------------------------------------------------

pub fn token_near_expiry_is_refreshed_before_billing_test() {
  // Advanced: tokens live 20 s and the portal refreshes 30 s ahead.
  let o =
    options()
    |> provider(testing.with_access_token_ttl(_, duration.seconds(20)))
  let o = app.Options(..o, refresh_margin: Some(duration.seconds(30)))
  use portal, b <- with_app(o)
  let b = sign_in(portal, b)
  assert testing.requests(portal.provider).refresh_grants == 1
  let _ = sign_in(portal, b)
  let stats = testing.requests(portal.provider)
  assert stats.refresh_grants == 2
  // Rotation: only the newest refresh token is live at the provider.
  assert stats.active_refresh_tokens == 1
}

pub fn billing_401_refreshes_and_retries_in_one_request_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  billing_api.deny_accepted_tokens(portal.billing_api)
  let _ = sign_in(portal, b)
  assert testing.requests(portal.provider).refresh_grants == 1

  // One correlation, set on Hellhound's client and on the billing client,
  // joins the Hellhound token call, its refresh outcome and both billing calls.
  let trace =
    telemetry.last_request_trace(portal.telemetry)
    |> list.map(telemetry.describe)
  assert list.contains(
    trace,
    "[http_gun.lifecycle] response_headers(401) (correlated)",
  )
  assert list.contains(
    trace,
    "[http_gun.lifecycle] response_headers(200) (correlated)",
  )
  assert list.any(trace, string.starts_with(
    _,
    "[hellhound.http.request] POST /token -> 200",
  ))
  assert list.contains(trace, "[hellhound.refresh] Refreshed")
}

pub fn concurrent_requests_share_one_refresh_test() {
  // Advanced: the provider answers refresh grants slowly, so two dashboard
  // requests that both see a 401 race for the same refresh.
  let o =
    options()
    |> provider(testing.with_refresh_delay(_, duration.milliseconds(300)))
  use portal, b <- with_app(o)
  let b = sign_in(portal, b)
  billing_api.deny_accepted_tokens(portal.billing_api)
  let results = process.new_subject()
  list.each([1, 2], fn(_) {
    process.spawn(fn() {
      let assert Ok(#(_, page)) =
        browser.get(b, portal.portal_url <> "/dashboard")
      process.send(results, page.status)
    })
  })
  let assert Ok(first) = process.receive(results, 4000)
  let assert Ok(second) = process.receive(results, 4000)
  assert #(first, second) == #(200, 200)
  let stats = testing.requests(portal.provider)
  // Hellhound's reservation let exactly one refresh token reach the provider,
  // and the request that lost the race waited for it (no polling here).
  assert stats.refresh_grants == 1
  assert stats.rejected_refresh_grants == 0
}

// --- Clock tolerance -----------------------------------------------------------

pub fn provider_clock_ahead_needs_tolerance_test() {
  // The provider's clock runs 20 s ahead: `iat` is in the future.
  {
    use portal, b <- with_app(options())
    testing.set_clock_skew(portal.provider, duration.seconds(20))
    let assert Ok(#(_, page)) =
      browser.visit(b, portal.portal_url <> "/dashboard")
    assert page.status == 401
    assert string.contains(page.body, "not_yet_valid")
    assert rows(portal) == 0
  }
  let tolerant =
    app.Options(..options(), clock_tolerance: Some(duration.seconds(60)))
  use portal, b <- with_app(tolerant)
  testing.set_clock_skew(portal.provider, duration.seconds(20))
  let _ = sign_in(portal, b)
  assert rows(portal) == 1
}

// --- Failure paths ---------------------------------------------------------------

pub fn tampered_callback_state_is_rejected_test() {
  use portal, b <- with_app(options())
  let assert Ok(#(b, login)) = browser.get(b, portal.portal_url <> "/login")
  // The login redirect goes to the provider's /authorize, which signs the
  // scripted user in and redirects to the callback.
  let assert Some(authorize) = login.location
  let assert Ok(#(b, approved)) = browser.get(b, authorize)
  let assert Some(callback) = approved.location
  let assert Ok(#(before, after)) = string.split_once(callback, "state=")
  let tampered = before <> "state=x" <> after
  let assert Ok(#(_, page)) = browser.get(b, tampered)
  assert page.status == 400
  assert string.contains(page.body, "no login cookie for this state")
  // The code was never exchanged and no session exists.
  assert testing.requests(portal.provider).code_grants == 0
  assert rows(portal) == 0
}

pub fn revoked_refresh_token_forces_relogin_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  testing.revoke_refresh_tokens(portal.provider, portal.options.subject)
  billing_api.deny_accepted_tokens(portal.billing_api)
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
  assert testing.requests(portal.provider).rejected_refresh_grants == 1
  assert rows(portal) == 0
  // Signing in again works.
  let _ = sign_in(portal, b)
  assert rows(portal) == 1
}

pub fn billing_down_keeps_the_session_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  billing_api.stop(portal.billing_api)
  let assert Ok(#(_, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 503
  assert string.contains(page.body, "Connection failed")
  assert string.contains(page.body, "not sent")
  assert rows(portal) == 1
  assert testing.requests(portal.provider).refresh_grants == 0
}

pub fn rate_limited_refresh_keeps_the_session_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  // The provider's rate limiter refuses the refresh before the grant is
  // processed: the refresh token is kept, so nobody signs in again.
  testing.set_refresh_answer(portal.provider, testing.RefreshRateLimited)
  billing_api.deny_accepted_tokens(portal.billing_api)
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 503
  assert page.location == None
  // The limiter lets go: the same session refreshes and works, with no
  // redirect to sign in.
  testing.set_refresh_answer(portal.provider, testing.RefreshWithoutIdToken)
  let assert Ok(#(_, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 200
  assert string.contains(page.body, "INV-1001")
}

// --- Durable sessions --------------------------------------------------------------

pub fn occupied_port_start_failure_does_not_kill_the_caller_test() {
  let handler = fn(_) { wisp.response(200) }
  let secret = wisp.random_string(64)
  let assert Ok(held) = server.start(handler, secret, None)
  let replies = process.new_subject()
  let caller =
    process.spawn_unlinked(fn() {
      let assert Error(_) = server.start_on(handler, secret, held.port, None)
      // A refused bind is a returned error. The caller must remain able to
      // start and stop another listener after handling it.
      let assert Ok(recovered) = server.start(handler, secret, None)
      server.stop(recovered)
      process.send(replies, True)
    })
  let monitor = process.monitor(caller)
  let observed =
    process.new_selector()
    |> process.select(replies)
    |> process.select_specific_monitor(monitor, fn(_) { False })
    |> process.selector_receive(5000)
  server.stop(held)
  assert observed == Ok(True)
}

pub fn caller_exit_releases_its_listener_test() {
  let handler = fn(_) { wisp.response(200) }
  let secret = wisp.random_string(64)
  let replies = process.new_subject()
  let _caller =
    process.spawn_unlinked(fn() {
      let release = process.new_subject()
      let assert Ok(listener) = server.start(handler, secret, None)
      process.send(replies, #(listener, release))
      let assert Ok(Nil) = process.receive(release, 5000)
    })
  let assert Ok(#(listener, release)) = process.receive(replies, 5000)
  let monitor = process.monitor(listener.pid)
  process.send(release, Nil)
  let assert Ok(Nil) =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(5000)
  // Nothing in this node holds the port any more: neither the listening
  // socket nor an accepted connection.
  assert bound_locally(listener.port) == False
}

@external(erlang, "sso_portal_test_ffi", "bound_locally")
fn bound_locally(port: Int) -> Bool

/// The portal binds its port once. A Hellhound restart keeps the same
/// listener, so the address in Hellhound's `redirect_uri` is never released
/// while the portal runs, and nothing else can take it in between.
pub fn a_hellhound_restart_keeps_the_portal_listener_test() {
  let assert Ok(portal) = app.start(options())
  assert bound_locally(portal.portal.port)
  let assert Ok(restarted) = app.restart_hellhound(portal)
  assert restarted.portal == portal.portal
  assert restarted.portal_url == portal.portal_url
  assert process.is_alive(portal.portal.pid)
  app.stop(restarted)
  assert bound_locally(portal.portal.port) == False
}

/// A start that fails after the portal bound its listener leaves no
/// listener behind: neither the portal's nor those started before it.
pub fn a_failed_start_stops_what_it_started_test() {
  let before = listening_sockets()
  // Hellhound refuses a refresh margin over an hour, after the portal binds.
  let assert Error(_) =
    app.start(app.Options(..options(), refresh_margin: Some(duration.hours(2))))
  assert eventually(2000, fn() { listening_sockets() == before })
}

@external(erlang, "sso_portal_test_ffi", "listening_sockets")
fn listening_sockets() -> Int

pub fn sessions_survive_a_hellhound_restart_test() {
  let assert Ok(portal) = app.start(options())
  let b =
    sign_in(portal, browser.new(testing.trust_anchor_der(portal.provider)))

  // Hellhound restarts: a new client with empty processes. Custody lives in
  // Postgres, so the same browser session still works and nobody
  // signed in again.
  let assert Ok(portal) = app.restart_hellhound(portal)
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 200
  assert string.contains(page.body, "INV-1001")
  assert rows(portal) == 1
  assert testing.requests(portal.provider).code_grants == 1

  // The restarted Hellhound can still refresh and log out the session.
  billing_api.deny_accepted_tokens(portal.billing_api)
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 200
  assert testing.requests(portal.provider).refresh_grants == 1
  let assert Ok(#(b, _)) = browser.post(b, portal.portal_url <> "/logout")
  assert testing.requests(portal.provider).active_refresh_tokens == 0
  browser.close(b)
  app.stop(portal)
}

pub fn a_wrong_sealing_key_denies_and_keeps_the_session_test() {
  let assert Ok(portal) = app.start(options())
  let b =
    sign_in(portal, browser.new(testing.trust_anchor_der(portal.provider)))
  let right_key = portal.sealing_key

  // A deploy with the wrong sealing key: custody's records do not open. A
  // new login would not fix that, so the request is denied and the row and
  // the cookie stay.
  let assert Ok(wrong_key) = config.sealing_key(crypto.strong_random_bytes(32))
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: wrong_key))
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 500
  assert page.location == None

  // The operator restores the key: the same browser session works, with no
  // redirect to sign in.
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: right_key))
  let assert Ok(#(b, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.status == 200
  assert string.contains(page.body, "INV-1001")
  browser.close(b)
  app.stop(portal)
}

pub fn logout_under_a_wrong_sealing_key_ends_the_session_test() {
  let assert Ok(portal) = app.start(options())
  let signed_in =
    sign_in(portal, browser.new(testing.trust_anchor_der(portal.provider)))
  let right_key = portal.sealing_key
  let assert Ok(wrong_key) = config.sealing_key(crypto.strong_random_bytes(32))
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: wrong_key))

  // Custody cannot be read, and the person signs out anyway.
  let assert Ok(#(_, page)) =
    browser.post(signed_in, portal.portal_url <> "/logout")
  assert page.url == portal.portal_url <> "/signed-out"

  // The key comes back. A kept copy of the cookie from before the logout
  // does not open the session again.
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: right_key))
  let assert Ok(#(_, page)) =
    browser.get(signed_in, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
  browser.close(signed_in)
  app.stop(portal)
}

/// A logout whose session row could not be deleted is not reported as done:
/// the cookie stays, and signing out again finishes once the store answers.
pub fn a_logout_that_cannot_delete_the_row_keeps_the_cookie_test() {
  let assert Ok(portal) = app.start(options())
  let signed_in =
    sign_in(portal, browser.new(testing.trust_anchor_der(portal.provider)))
  let right_key = portal.sealing_key
  let assert Ok(wrong_key) = config.sealing_key(crypto.strong_random_bytes(32))
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: wrong_key))

  // The store refuses every delete of a portal session.
  let assert Ok(_) =
    pog.query(
      "create function refuse_session_delete() returns trigger
       language plpgsql as $$ begin raise exception 'refused'; end $$",
    )
    |> pog.execute(portal.db)
  let assert Ok(_) =
    pog.query(
      "create trigger refuse_session_delete before delete on portal_sessions
       for each row execute function refuse_session_delete()",
    )
    |> pog.execute(portal.db)
  let assert Ok(#(signed_in, page)) =
    browser.post(signed_in, portal.portal_url <> "/logout")
  assert page.status == 503

  // The store answers again: the same browser signs out, and the session
  // is gone once the key comes back.
  let assert Ok(_) =
    pog.query("drop trigger refuse_session_delete on portal_sessions")
    |> pog.execute(portal.db)
  let assert Ok(#(signed_in, page)) =
    browser.post(signed_in, portal.portal_url <> "/logout")
  assert page.url == portal.portal_url <> "/signed-out"
  let assert Ok(portal) =
    app.restart_hellhound(app.App(..portal, sealing_key: right_key))
  let assert Ok(#(_, page)) =
    browser.get(signed_in, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
  browser.close(signed_in)
  app.stop(portal)
}

pub fn hellhound_records_hold_nothing_readable_test() {
  use portal, b <- with_app(options())
  let _ = sign_in(portal, b)
  let reference = custody_reference(portal)
  let assert Ok(session) =
    hellhound.restore_session(portal.hellhound, reference)
  let assert Ok(access) = hellhound.access_token(portal.hellhound, session)
  let assert Ok(pog.Returned(rows: sealed, ..)) =
    pog.query("select sealed from hellhound_records")
    |> pog.returning(decode.at([0], decode.bit_array))
    |> pog.execute(portal.db)
  // Custody is in the table, sealed: neither the token nor the reference
  // nor the subject appears in any row.
  assert sealed != []
  let forbidden = [
    hellhound.access_token_value(access.token),
    reference,
    portal.options.subject,
  ]
  assert list.all(sealed, fn(row) {
    list.all(forbidden, fn(text) {
      !string.contains(
        bit_array.base16_encode(row),
        bit_array.base16_encode(<<text:utf8>>),
      )
    })
  })
}

pub fn the_postgres_store_passes_hellhound_conformance_test() {
  let assert Ok(#(db, pool)) = app.connect_database()
  let table = "hellhound_conformance_records"
  let assert Ok(Nil) = hellhound_records.migrate(db, table)
  assert testing.check_store(hellhound_records.new(db, table)) == Ok(Nil)
  app.stop_database(pool)
}

pub fn a_session_ended_elsewhere_sends_the_user_to_login_test() {
  use portal, b <- with_app(options())
  let b = sign_in(portal, b)
  let assert Ok(session) =
    hellhound.restore_session(portal.hellhound, custody_reference(portal))
  let assert Ok(_) =
    hellhound.logout(portal.hellhound, session, hellhound.default_logout())
  let assert Ok(#(_, page)) = browser.get(b, portal.portal_url <> "/dashboard")
  assert page.location == Some(portal.portal_url <> "/login")
  assert rows(portal) == 0
}

pub fn logout_with_a_stale_session_revision_ends_custody_test() {
  // Two requests hold the same session; one refreshes, the other logs out
  // with the revision it read before the refresh. Logout is by reference.
  use portal, b <- with_app(options())
  let _ = sign_in(portal, b)
  let reference = custody_reference(portal)
  let assert Ok(held) = hellhound.restore_session(portal.hellhound, reference)
  let assert Ok(_) = hellhound.refresh(portal.hellhound, held)
  let assert Ok(hellhound.LoggedOut(revocation: hellhound.Revoked, ..)) =
    hellhound.logout(portal.hellhound, held, hellhound.default_logout())
  // The session the user asked to end is gone from custody.
  let assert Error(hellhound.SessionNotFound) =
    hellhound.restore_session(portal.hellhound, reference)
  Nil
}

fn custody_reference(portal: App) -> String {
  let assert Ok(pog.Returned(rows: [reference], ..)) =
    pog.query(
      "select hellhound_reference from portal_sessions where subject = $1",
    )
    |> pog.parameter(pog.text(portal.options.subject))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(portal.db)
  reference
}

// The writer must actually wait on PostgreSQL's row lock before expiry.
pub fn guarded_write_waiting_on_a_row_lock_cannot_outlive_its_deadline_test() {
  let assert Ok(#(db, pool)) = app.connect_database()
  let table = "hellhound_deadline_records"
  let assert Ok(Nil) = hellhound_records.migrate(db, table)
  let records = hellhound_records.new(db, table)
  let original =
    store.Record(
      key: "queued",
      version: 1,
      expires_at: timestamp.add(timestamp.system_time(), duration.hours(1)),
      sealed: <<1, 2, 3>>,
    )
  let assert Ok(store.Written) = store.put(records, original, store.Absent)
  let assert Ok(Some(original)) = store.get(records, original.key)
  let replies = process.new_subject()
  let assert Ok(Nil) =
    pog.transaction(db, fn(connection) {
      let assert Ok(_) =
        pog.query(
          "select version from hellhound_deadline_records where key = 'queued' for update",
        )
        |> pog.execute(connection)
      let assert Ok(pog.Returned(rows: [deadline], ..)) =
        pog.query(
          "select (extract(epoch from clock_timestamp() + interval '2 seconds') * 1000000)::bigint",
        )
        |> pog.returning(decode.at([0], pog.timestamp_decoder()))
        |> pog.execute(connection)
      process.spawn(fn() {
        process.send(
          replies,
          store.put(
            records,
            store.Record(..original, version: 2, sealed: <<9>>),
            store.AtVersionBefore(1, deadline),
          ),
        )
      })
      let assert Ok(pog.Returned(rows: [holder], ..)) =
        pog.query("select pg_backend_pid()")
        |> pog.returning(decode.at([0], decode.int))
        |> pog.execute(connection)
      wait_for_guarded_writer(db, holder, 100)
      // Assert that the observed lock wait began while the guard was valid.
      let #(seconds, nanos) =
        timestamp.to_unix_seconds_and_nanoseconds(deadline)
      let assert Ok(pog.Returned(rows: [True], ..)) =
        pog.query(
          "select clock_timestamp() < to_timestamp($1::bigint / 1000000.0)",
        )
        |> pog.parameter(pog.int(seconds * 1_000_000 + nanos / 1000))
        |> pog.returning(decode.at([0], decode.bool))
        |> pog.execute(connection)
      let assert Ok(_) =
        pog.query("select 1 from pg_sleep(2.1)") |> pog.execute(connection)
      Ok(Nil)
    })
  assert process.receive(replies, 3000) == Ok(Ok(store.DeadlineElapsed))
  assert store.get(records, original.key) == Ok(Some(original))
  app.stop_database(pool)
}

fn wait_for_guarded_writer(
  db: pog.Connection,
  holder: Int,
  remaining: Int,
) -> Nil {
  let assert Ok(pog.Returned(rows: [waiting], ..)) =
    pog.query(
      "select exists (select 1 from pg_stat_activity where $1 = any(pg_blocking_pids(pid)))",
    )
    |> pog.parameter(pog.int(holder))
    |> pog.returning(decode.at([0], decode.bool))
    |> pog.execute(db)
  case waiting {
    True -> Nil
    False -> {
      assert remaining > 0
      process.sleep(10)
      wait_for_guarded_writer(db, holder, remaining - 1)
    }
  }
}

// A connection lost during COMMIT is not a confirmed storage refusal.
pub fn commit_connection_loss_preserves_unknown_outcome_test() {
  let assert Ok(#(db, pool)) = app.connect_database()
  let table = "hellhound_commit_loss_records"
  let assert Ok(Nil) = hellhound_records.migrate(db, table)
  let records = hellhound_records.new(db, table)
  let original =
    store.Record(
      key: "commit_loss",
      version: 1,
      expires_at: timestamp.add(timestamp.system_time(), duration.hours(1)),
      sealed: <<1, 2, 3>>,
    )
  let assert Ok(store.Written) = store.put(records, original, store.Absent)
  let assert Ok(Some(original)) = store.get(records, original.key)
  let assert Ok(_) =
    pog.query(
      "create function disconnect_custody_commit() returns trigger language plpgsql as $$ begin perform pg_terminate_backend(pg_backend_pid()); return new; end $$",
    )
    |> pog.execute(db)
  let assert Ok(_) =
    pog.query(
      "create constraint trigger disconnect_custody_commit after update on hellhound_commit_loss_records deferrable initially deferred for each row execute function disconnect_custody_commit()",
    )
    |> pog.execute(db)
  assert store.put(
      records,
      store.Record(..original, version: 2, sealed: <<9>>),
      store.AtVersionBefore(
        1,
        timestamp.add(timestamp.system_time(), duration.minutes(1)),
      ),
    )
    == Error(store.StoreOutcomeUnknown)
  // Independent subsequent evidence can settle this attempt; the failed
  // acknowledgement itself must not claim that knowledge.
  assert store.get(records, original.key) == Ok(Some(original))
  app.stop_database(pool)
}

// --- Telemetry ---------------------------------------------------------------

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

/// The collector's process owns its handlers: they record the portal's
/// requests while the portal runs, and once it stops they are detached and
/// the collector holds nothing.
pub fn telemetry_handlers_live_as_long_as_the_portal_test() {
  let assert Ok(portal) = app.start(options())
  let b = browser.new(testing.trust_anchor_der(portal.provider))
  let _ = sign_in(portal, b)
  browser.close(b)
  assert telemetry.records(portal.telemetry) != []
  app.stop(portal)
  assert eventually(2000, fn() {
    collector_handlers("sinal/collector:sso_portal_telemetry") == 0
  })
  assert telemetry.records(portal.telemetry) == []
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

// --- Keys --------------------------------------------------------------------

/// Runs `body` with `variable` set to `value`, or unset for `Error(Nil)`,
/// and puts the test value back afterwards.
fn with_variable(
  variable: String,
  value: Result(String, Nil),
  restore: String,
  body: fn() -> a,
) -> a {
  case value {
    Ok(value) -> envoy.set(variable, value)
    Error(Nil) -> envoy.unset(variable)
  }
  let result = body()
  envoy.set(variable, restore)
  result
}

/// The portal refuses to start without its keys, or with keys that would
/// not keep sealed custody and signed cookies across a restart, and names
/// the variable at fault.
pub fn the_portal_does_not_start_without_valid_keys_test() {
  let refused = fn(variable, value, restore) {
    use <- with_variable(variable, value, restore)
    let assert Error(reason) = app.start(options())
    assert string.contains(reason, variable)
  }
  refused(sealing_key_variable, Error(Nil), test_sealing_key)
  refused(sealing_key_variable, Ok("not a key"), test_sealing_key)
  // 31 bytes, and 32 zero bytes.
  refused(sealing_key_variable, Ok(string.repeat("ab", 31)), test_sealing_key)
  refused(sealing_key_variable, Ok(string.repeat("00", 32)), test_sealing_key)
  refused(secret_key_base_variable, Error(Nil), test_secret_key_base)
  refused(secret_key_base_variable, Ok("short"), test_secret_key_base)
}

/// A sealing key is accepted as hex or as base64 of 32 bytes.
pub fn a_sealing_key_is_hex_or_base64_test() {
  let bytes = crypto.strong_random_bytes(32)
  let secret = test_secret_key_base
  let assert Ok(_) =
    keys.from(
      sealing_key: Ok(bit_array.base16_encode(bytes)),
      secret_key_base: Ok(secret),
    )
  let assert Ok(_) =
    keys.from(
      sealing_key: Ok(bit_array.base64_encode(bytes, True)),
      secret_key_base: Ok(secret),
    )
}
