//// Test support: an application on its own schema of the disposable
//// cluster, the provider it pays through, staff signing in to the desk's
//// MCP endpoint, and waiting on what the jobs do.

import decisions
import decisions/fact
import decisions/model
import decisions/occurrence.{type Occurrence}
import decisions/tries
import decisions/vocabulary.{
  type Recommender, FromRun, Manifest, Recommendation, RunAction, Subject,
  Trigger,
}
import decisions_postgres
import fabric/run
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/time/duration
import payout_desk/agent as payout_agent
import payout_desk/app.{type App, type Settings}
import payout_desk/db
import payout_desk/domain.{type Payout}
import payout_desk/jobs
import payout_desk/provider
import payout_desk/reads
import payout_desk/world
import relay/client as mcp

@external(erlang, "erlang", "unique_integer")
fn unique_integer(options: List(Positive)) -> Int

type Positive {
  Positive
}

pub fn unique() -> Int {
  unique_integer([Positive])
}

/// Settings for a test: a schema of its own, a provider of its own, and a
/// policy version 1 whose undo window is short enough to wait out.
pub fn settings(name: String) -> Settings {
  let assert Ok(url) = app.database_url()
  let assert Ok(provider) = provider.start()
  app.settings(url, schema: name <> "_" <> int.to_string(unique()), provider:)
  |> fn(s) { app.Settings(..s, hold: duration.seconds(1)) }
}

pub fn start(settings: Settings) -> App {
  let assert Ok(running) = app.start(settings)
  let assert Ok(Nil) = world.seed(running.db)
  running
}

/// Run `body` against a started application, then stop it and its
/// provider.
pub fn with_app(
  name: String,
  change: fn(Settings) -> Settings,
  body: fn(App) -> a,
) -> a {
  let settings = change(settings(name))
  let running = start(settings)
  let answer = body(running)
  app.stop(running)
  provider.stop(settings.provider)
  answer
}

/// Wait until `ready` holds, checking every 50 ms, at most `within` ms.
pub fn eventually(within: Int, ready: fn() -> Bool) -> Bool {
  case ready() {
    True -> True
    False ->
      case within <= 0 {
        True -> False
        False -> {
          process.sleep(50)
          eventually(within - 50, ready)
        }
      }
  }
}

/// Dora asks about `order`, whose dispute ended with `status`, owing her
/// `owed_cents`. Returns the occurrence her agent's gated call became.
pub fn ask(
  running: App,
  request: String,
  order: String,
  status: String,
  owed_cents: Int,
) -> String {
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status:,
      owed_cents:,
      fee_cents: owed_cents / 4,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request(request, order),
      requested_by: world.fiona,
    )
  let assert Ok(id) = app.occurrence_of(running, request, 15_000)
  id
}

pub fn read(running: App, id: String) -> Occurrence(Payout) {
  let assert Ok(known) =
    decisions_postgres.transaction(running.deps.pool, decisions.read(
      app.payout_desk(running),
      _,
      occurrence: key(id),
    ))
  known
}

/// The record key `id` is: an occurrence id the application gave.
pub fn key(id: String) -> decisions.Key {
  let assert Ok(key) = decisions.key(id)
  key
}

/// The key of `request`'s payout record (`jobs.request_key`).
pub fn payout_key(request: String) -> decisions.Key {
  let assert Ok(key) = jobs.request_key(request)
  key
}

/// Wait until the occurrence's status is `name`.
pub fn reaches(running: App, id: String, name: String, within: Int) -> Bool {
  eventually(within, fn() {
    occurrence.status_name(read(running, id).status) == name
  })
}

/// What Dora was told about this payout, waiting for it.
pub fn told(running: App, id: String, within: Int) -> Option(db.Told) {
  let found =
    eventually(within, fn() {
      case db.told(running.db, id) {
        Ok(Some(_)) -> True
        _ -> False
      }
    })
  case found {
    True -> db.told(running.db, id) |> result.unwrap(None)
    False -> None
  }
}

/// An MCP client signed in as `subject`.
pub fn desk(running: App, subject: String) -> mcp.Client {
  connect(running, Some(app.token(running, subject)))
}

pub fn connect(running: App, token: Option(String)) -> mcp.Client {
  let assert Ok(config) = mcp.http(running.mcp_url)
  let bearer = case token {
    Some(token) -> [#("authorization", "Bearer " <> token)]
    None -> []
  }
  let assert Ok(client) =
    config
    |> mcp.with_timeout(duration.seconds(10))
    |> mcp.with_headers(fn() { bearer })
    |> mcp.connect
  client
}

pub fn first(items: List(a)) -> a {
  let assert [item, ..] = items
  item
}

pub fn count(items: List(a), keep: fn(a) -> Bool) -> Int {
  list.length(list.filter(items, keep))
}

/// True the first time it is called with `key` on this node.
@external(erlang, "payout_desk_test_ffi", "once")
pub fn once(key: String) -> Bool

/// Run `work` in `count` processes released at once, and collect their
/// results in any order.
pub fn race(count: Int, work: fn(Int) -> a) -> List(a) {
  let results = process.new_subject()
  let ready = process.new_subject()
  let indexes =
    int.range(from: 0, to: count, with: [], run: fn(acc, n) { [n, ..acc] })
  list.each(indexes, fn(n) {
    process.spawn(fn() {
      let go = process.new_subject()
      process.send(ready, go)
      let _ = process.receive(go, 60_000)
      process.send(results, work(n))
    })
  })
  let gates =
    list.map(indexes, fn(_) {
      let assert Ok(go) = process.receive(ready, 10_000)
      go
    })
  list.each(gates, fn(go) { process.send(go, Nil) })
  list.map(gates, fn(_) {
    let assert Ok(result) = process.receive(results, 30_000)
    result
  })
}

/// Open the card and give a verdict in one transaction, as `subject`.
pub fn decide(
  running: App,
  id: String,
  subject: String,
  verdict: vocabulary.Verdict(Payout),
) -> Result(decisions.VerdictAnswer(Payout), decisions.Refusal) {
  let assert Ok(validator) = db.validator(running.db, subject)
  decisions_postgres.transaction(running.deps.pool, fn(tx) {
    use card <- result.try(
      decisions.open(
        app.payout_desk(running),
        tx,
        occurrence: key(id),
        by: validator,
        latest: fn(ref) { ref.revision },
      ),
    )
    decisions.decide(app.payout_desk(running), tx, card, verdict)
  })
}

/// Open the card as `subject`, in a transaction of its own.
pub fn open(
  running: App,
  id: String,
  subject: String,
) -> decisions.Card(Payout) {
  let assert Ok(validator) = db.validator(running.db, subject)
  let assert Ok(card) =
    decisions_postgres.transaction(
      running.deps.pool,
      decisions.open(
        app.payout_desk(running),
        _,
        occurrence: key(id),
        by: validator,
        latest: fn(ref) { ref.revision },
      ),
    )
  card
}

/// Give a verdict on a card shown earlier, by its ticket.
pub fn decide_on(
  running: App,
  card: decisions.Card(Payout),
  verdict: vocabulary.Verdict(Payout),
) -> Result(decisions.VerdictAnswer(Payout), decisions.Refusal) {
  let holder = decisions.holder(card)
  decisions_postgres.transaction(running.deps.pool, fn(tx) {
    use card <- result.try(decisions.resume(
      app.payout_desk(running),
      tx,
      decisions.ticket(card),
      by: holder,
    ))
    decisions.decide(app.payout_desk(running), tx, card, verdict)
  })
}

pub fn corrected(amount: Int) -> fn(Payout) -> vocabulary.Verdict(Payout) {
  fn(standing: Payout) {
    vocabulary.Correct(
      domain.Payout(..standing, amount_cents: cents(amount)),
      vocabulary.Reason("chargeback_fee", Some("the seller bears the fee")),
    )
  }
}

/// File `output` for `request` as the application did before the reads
/// were derived from the run, recommended by `by`: each read captured as
/// evidence under its tool's name and the bare id it was asked about, the
/// recommendation reporting those references, the request as its trigger
/// and the handed-over call as its explanation. No agent runs, and `output` is written as
/// given, as a proposal that named its own seller and order was. Returns
/// the occurrence.
pub fn filed_before(
  running: App,
  request: domain.Request,
  output: Payout,
  by by: Recommender,
) -> String {
  let conn = running.db
  let assert Ok(db.Recorded) = db.put_request(conn, request, world.fiona)
  let captured =
    list.map(
      [
        #(domain.read_order, request.order),
        #(domain.read_dispute, request.order),
        #(domain.read_history, request.seller),
      ],
      fn(read) {
        let assert Ok(content) =
          model.capture(
            db.evidence(),
            conn,
            name: read.0,
            argument: read.1,
            fetch: fn() { reads.fetch(conn, read.0, read.1) },
          )
        model.reference(name: read.0, argument: read.1, content:)
      },
    )
  let assert Ok(received) = vocabulary.reads(captured)
  let action =
    run.ActionRef(
      run: payout_agent.run_id(request.id, 0),
      id: run.ActionId(turn: 2, call_id: "p1"),
    )
  let #(ref, _) = db.request_document(request)
  let proposal =
    decisions.proposal(
      context: Manifest(refs: [ref], renderer: "payout-1"),
      recommending: Recommendation(
        output:,
        by:,
        explanation: RunAction(
          run: run.id_to_string(action.run),
          action: run.action_id_to_string(action.id),
        ),
        signals: [
          fact.set(domain.dispute_for_seller(), False),
          fact.set(domain.recent_chargeback(), False),
        ],
        reads: received,
      ),
    )
    |> decisions.asked_by(world.fiona)
    |> decisions.hanging_from(FromRun(run.id_to_string(action.run)))
  let expectation =
    decisions.expectation(
      trigger: Trigger("request", request.id),
      about: Subject("seller", request.seller),
      recommend_by: decisions.Within(duration.hours(48)),
      tries: tries.one,
    )
  let assert Ok(known) =
    decisions_postgres.transaction_with(
      running.deps.pool,
      lift: fn(error) { decisions.describe(decisions.StoreFailed(error)) },
      body: fn(tx) {
        use known <- result.try(
          decisions.recommend_once(
            app.payout_desk(running),
            tx,
            key: payout_key(request.id),
            expectation:,
            proposal:,
          )
          |> result.try(decisions.once_occurrence)
          |> result.map_error(decisions.describe),
        )
        let id = decisions.key_to_string(known.id)
        db.admitted(decisions_postgres.connection(tx), request.id, id)
        |> result.replace(id)
        |> result.map_error(db.describe)
      },
    )
  known
}

/// `amount` as an amount to pay; it is more than zero.
pub fn cents(amount: Int) -> domain.Cents {
  let assert Ok(cents) = domain.cents(amount)
  cents
}
