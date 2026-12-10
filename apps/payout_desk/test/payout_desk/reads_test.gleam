//// What a handed-over call's recommendation carries as the reads its model
//// received: each read once, named by its tool and its question as
//// canonical JSON, with its content kept as evidence, and no read at two
//// contents. The reads are declared with `tool.read`, so a model that asks
//// one question twice is answered from its first read. A call that cannot
//// be filed, because its run holds two contents for one read or its
//// arguments are not a proposal, is kept on the request's record as a failed
//// attempt, once; the job is delivered again, and its next delivery starts
//// a fresh run.
//// A request whose runs keep failing lapses at its deadline, or is given
//// up once its tries are spent; one whose agent job ends for good is
//// abandoned.

import decisions
import decisions/ending
import decisions/fact
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{type Ref, RunAction}
import decisions/wire
import decisions_fabric
import decisions_postgres
import fabric
import fabric/run
import fabric/tool
import gleam/erlang/process.{type Subject}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import grind/admin
import grind/job
import grind/testing
import grind/worker
import json/blueprint/codec
import payout_desk/agent.{type Session, Session} as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/domain.{type OrderQuery, OrderQuery}
import payout_desk/jobs
import payout_desk/reads
import payout_desk/review
import payout_desk/world
import support

/// The argument the record names a read of `order`'s dispute by.
fn dispute_argument(order: String) -> String {
  let assert Ok(argument) =
    decisions_fabric.argument(domain.dispute_read(), OrderQuery(order))
  argument
}

/// The request's record, begun or not.
fn record(running: App, request: String) -> decisions.Record(domain.Payout) {
  let assert Ok(found) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request),
    ))
  found
}

/// The agent jobs that have finished.
fn finished(running: App) -> List(admin.JobSummary) {
  let assert Ok(found) =
    admin.list(
      running.jobs,
      admin.query(limit: 100) |> admin.in_queue(jobs.queue),
    )
  list.filter(found, fn(summary) {
    summary.worker_id == "payout.agent" && option.is_some(summary.finished_at)
  })
}

/// Answer the model's turns as they come, changing the order's dispute
/// before each one, until `done`. Returns how many turns were answered.
fn changing(
  running: App,
  turns: Subject(Subject(Nil)),
  order: String,
  answered: Int,
  done: fn() -> Bool,
) -> Int {
  case done() {
    True -> answered
    False ->
      case process.receive(turns, 50) {
        Error(Nil) -> changing(running, turns, order, answered, done)
        Ok(turn) -> {
          let assert Ok(dispute) = db.dispute(running.db, order)
          let assert Ok(Nil) =
            db.put_dispute(
              running.db,
              domain.Dispute(
                ..dispute,
                note: "reviewed " <> int.to_string(answered + 1),
              ),
            )
          process.send(turn, Nil)
          changing(running, turns, order, answered + 1, done)
        }
      }
  }
}

/// A request about `order`, whose dispute owes Dora 80.00, queued for its
/// agent.
fn requested(running: App, request: String, order: String) -> Nil {
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request(request, order),
      requested_by: world.fiona,
    )
  Nil
}

/// The content kept as evidence under `ref`.
fn kept(running: App, ref: Ref) -> String {
  let assert Ok(content) = db.evidence().get(running.db, ref)
  content
}

/// Every read is named by its tool and its question as canonical JSON, and
/// its content is the evidence kept under that reference.
pub fn a_filed_call_names_each_read_by_its_question_test() {
  use running <- support.with_app("named", fn(s) { s })
  let id = support.ask(running, "r-k0", "O-7100", "partial", 8000)
  let known = support.read(running, id)
  let received = vocabulary.received(known.recommendation.reads)
  assert list.map(received, fn(ref) { #(ref.kind, ref.id) })
    == [
      #(domain.read_order, "{\"order\":\"O-7100\"}"),
      #(domain.read_dispute, "{\"order\":\"O-7100\"}"),
      #(domain.read_history, "{\"seller\":\"dora\"}"),
    ]
  list.each(received, fn(ref) {
    assert model.reference(
        name: ref.kind,
        argument: ref.id,
        content: kept(running, ref),
      )
      == ref
  })
  let assert [_, dispute, _] = received
  let assert Ok(read) =
    codec.decode_json(domain.dispute_codec(), kept(running, dispute))
  assert read.seller_owed_cents == 8000
}

/// A model that reads the dispute twice and receives one content made one
/// read: its call is filed as any other.
pub fn a_model_that_rereads_an_unchanged_dispute_is_filed_test() {
  use running <- support.with_app("rereads", fn(s) {
    app.Settings(..s, script: payout_agent.Rereads)
  })
  let id = support.ask(running, "r-k1", "O-7101", "partial", 8000)
  let known = support.read(running, id)
  assert list.map(vocabulary.received(known.recommendation.reads), fn(ref) {
      ref.kind
    })
    == [domain.read_order, domain.read_dispute, domain.read_history]
  assert known.attempts == []
}

/// The dispute changes between the model's turns, and the model reads it
/// again. The read is declared with `tool.read`, so Fabric answers the
/// second call from the first: the run read one world, the call is filed,
/// and the record holds the dispute as it was first read.
pub fn a_dispute_read_again_after_it_changed_is_the_first_read_test() {
  let turns = process.new_subject()
  use running <- support.with_app("recalled", fn(s) {
    app.Settings(..s, script: payout_agent.Rereads, model_fault: fn() {
      process.call(turns, 10_000, fn(turn) { turn })
      False
    })
  })
  let order = "O-7103"
  requested(running, "r-k3", order)
  // Three turns: the reads, the dispute read again, the proposal.
  let answered =
    changing(running, turns, order, 0, fn() { finished(running) != [] })
  assert answered == 3

  let assert Ok(Some(id)) = db.occurrence_of(running.db, "r-k3")
  let known = support.read(running, id)
  assert known.attempts == []
  let assert [_, dispute, _] = vocabulary.received(known.recommendation.reads)
  assert dispute.id == dispute_argument(order)
  let assert Ok(read) =
    codec.decode_json(domain.dispute_codec(), kept(running, dispute))
  assert read.note == "reviewed 1"

  // The second call ran no body: it took the first call's result.
  let session =
    Session(request: "r-k3", seller: world.dora, db: running.db, settled: None)
  let assert Ok(handle) =
    fabric.open(
      running.deps.runs,
      running.deps.agent,
      session,
      payout_agent.run_id("r-k3", 0),
    )
  let assert Ok(snapshot) = fabric.snapshot(handle)
  let assert [first, again] =
    list.filter(snapshot.actions, fn(a) { a.call.name == domain.read_dispute })
  assert first.recalled_from == None
  assert again.recalled_from == Some(first.id)
  assert again.state == first.state
}

/// A dispute read bound with `tool.bind`, which Fabric asks again on every
/// call: what the agent's read would be if it were not declared a read.
fn asked_every_time() -> List(tool.Tool(Session)) {
  payout_agent.tools_with(
    dispute: tool.bind(
      domain.dispute_read(),
      fn(session: Session, _call, q: OrderQuery) {
        db.dispute(session.db, q.order)
      },
      fn(error) { tool.Explain(db.describe(error)) },
    ),
    propose: payout_agent.propose_tool(),
  )
}

/// Answer `left` of the model's turns, changing the order's dispute before
/// each one.
fn changing_turns(
  running: App,
  turns: Subject(Subject(Nil)),
  order: String,
  left: Int,
) -> Nil {
  case left {
    0 -> Nil
    _ -> {
      let assert Ok(turn) = process.receive(turns, 10_000)
      let assert Ok(dispute) = db.dispute(running.db, order)
      let assert Ok(Nil) =
        db.put_dispute(
          running.db,
          domain.Dispute(..dispute, note: "reviewed, " <> int.to_string(left)),
        )
      process.send(turn, Nil)
      changing_turns(running, turns, order, left - 1)
    }
  }
}

/// Whether the delivery settled its try as failed because its call was
/// not filed: the job is delivered again, without a counted attempt.
fn failed(response: worker.Response(String, String)) -> Bool {
  case response {
    worker.Snoozed(reason:, ..) -> string.starts_with(reason, "not filed: ")
    _ -> False
  }
}

/// A run whose dispute read is not declared a read (`asked_every_time`)
/// reads the dispute twice while it changes between the model's turns, so
/// it holds two contents for one read. Its call is not filed: the record
/// keeps one failed attempt that names the read, also when two deliveries
/// admit the same ended run at once, and the job is delivered again. The
/// next delivery's try has the next number, so it starts a fresh run with
/// the deployed agent, whose read is declared, and files the payout.
///
/// A delivery that takes its try after another has settled the failure
/// is such a next delivery: it starts the fresh run and may file. So two
/// deliveries only both fail on the call when both take the same try
/// before either settles it. The test holds every delivery at `before_admit`,
/// which is after its read of the record and its run and before its
/// admitting transaction, and lets the two go once both are there.
pub fn a_contradicted_call_is_a_failed_attempt_and_a_fresh_run_files_test() {
  let turns = process.new_subject()
  let held = process.new_subject()
  // Nothing delivers the agent job: the test delivers it.
  use running <- support.with_app("contradicted", fn(s) {
    app.Settings(..s, consumers: False, before_admit: fn() {
      process.call(held, 20_000, fn(go) { go })
    })
  })
  // Deliver the job in a process of its own, `count` times at once, and
  // let the deliveries admit once all of them have their run.
  let delivered = fn(count: Int) {
    let responses = process.new_subject()
    list.each(list.repeat(Nil, count), fn(_) {
      process.spawn(fn() {
        process.send(responses, jobs.propose(running.deps, running.db, "r-k2"))
      })
    })
    let waiting =
      list.map(list.repeat(Nil, count), fn(_) {
        let assert Ok(go) = process.receive(held, 20_000)
        go
      })
    list.each(waiting, process.send(_, Nil))
    list.map(waiting, fn(_) {
      let assert Ok(response) = process.receive(responses, 20_000)
      response
    })
  }
  let order = "O-7102"
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-k2", order)
  let assert Ok(rereading) =
    payout_agent.build(
      payout_agent.recommender_id,
      payout_agent.Rereads,
      fn() {
        process.call(turns, 10_000, fn(turn) { turn })
        False
      },
      asked_every_time,
    )
  let session =
    Session(
      request: request.id,
      seller: request.seller,
      db: running.db,
      settled: None,
    )
  let driven = process.new_subject()
  process.spawn(fn() {
    process.send(
      driven,
      payout_agent.drive(
        running.deps.runs,
        rereading,
        session,
        id: payout_agent.run_id(request.id, 0),
        prompt: payout_agent.prompt(request),
        within: duration.seconds(20),
      ),
    )
  })
  // Three turns: the reads, the dispute read again, the proposal.
  changing_turns(running, turns, order, 3)
  let assert Ok(Ok(payout_agent.HandedOver(..))) =
    process.receive(driven, 20_000)

  // The filing job finds the ended run, twice at once: both deliveries
  // hold the same ended run before either admits it.
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let both = delivered(2)
  assert list.length(both) == 2
  assert list.all(both, failed)
  let assert decisions.NotBegun(pending) = record(running, "r-k2")
  let assert [attempt] = pending.attempts
  let cause =
    model.Contradicted(
      read: domain.read_dispute,
      argument: dispute_argument(order),
    )
  assert attempt.failure.cause == cause
  assert attempt.failure.reads == vocabulary.no_reads
  // A failed try's trigger is the expectation's, the request; the
  // record's one attempt is the first try, whose number named its run
  // (`payout_agent.run_id("r-k2", 0)`).
  assert attempt.trigger == vocabulary.Trigger("request", "r-k2")
  assert pending.ended == None
  assert db.occurrence_of(running.db, "r-k2") == Ok(None)
  // The review shows the request as failing, with why.
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  assert review.summary(records).without_payout
    == [
      review.Unpaid(
        request: "r-k2",
        attempts: 1,
        last: Some(model.describe(cause)),
        ended: None,
      ),
    ]

  // The next delivery starts the request's second run, with the deployed
  // agent, and files what it proposes. One after that finds it filed, and
  // drives no run: it never reaches the admission.
  let assert [worker.Succeeded(id)] = delivered(1)
  assert jobs.propose(running.deps, running.db, "r-k2") == worker.Succeeded(id)
  let known = support.read(running, id)
  assert list.map(known.attempts, fn(a) { a.failure.cause }) == [cause]
  let assert RunAction(run: fresh, ..) = known.recommendation.explanation
  assert fresh == run.id_to_string(payout_agent.run_id("r-k2", 1))
  assert list.map(vocabulary.received(known.recommendation.reads), fn(ref) {
      ref.kind
    })
    == [domain.read_order, domain.read_dispute, domain.read_history]
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  assert review.summary(records).without_payout == []
}

/// The proposal as an earlier agent version declared it: the seller
/// alone. Fabric checks a call's arguments against this definition before
/// the policy hands the call over.
fn proposing_a_seller() -> List(tool.Tool(Session)) {
  payout_agent.tools_with(
    dispute: payout_agent.dispute_tool(),
    propose: tool.bind(
      tool.define(
        payout_agent.propose,
        "Propose a payout to the seller.",
        {
          use seller <- codec.field("seller", codec.string(), get: fn(s) { s })
          codec.success(seller)
        },
        domain.truth_codec(),
      ),
      fn(_session: Session, _call, _seller) { Error(Nil) },
      fn(_) { tool.Explain("a payout is decided by finance") },
    ),
  )
}

/// A run handed over a call whose arguments are not a proposal: its agent
/// version proposed with the seller alone, and the filing job is delivered
/// after the version deployed now replaced it. The call is not filed: the
/// record keeps one failed attempt with the cause `Undecodable` and the
/// reads the model received, their content kept as evidence, and the job
/// fails. Grind delivers it again, and the request's second run, with the
/// deployed proposal, files the payout.
pub fn a_call_that_is_not_a_payout_is_a_failed_attempt_and_a_fresh_run_files_test() {
  use running <- support.with_app("undecodable", fn(s) { s })
  let order = "O-7104"
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-k4", order)
  let assert Ok(earlier) =
    payout_agent.build(
      payout_agent.recommender_id,
      payout_agent.Malformed,
      fn() { False },
      proposing_a_seller,
    )
  let session =
    Session(
      request: request.id,
      seller: request.seller,
      db: running.db,
      settled: None,
    )
  let assert Ok(payout_agent.HandedOver(..)) =
    payout_agent.drive(
      running.deps.runs,
      earlier,
      session,
      id: payout_agent.run_id(request.id, 0),
      prompt: payout_agent.prompt(request),
      within: duration.seconds(10),
    )

  // The filing job finds the ended run, fails, and is delivered again.
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let assert Ok(id) = app.occurrence_of(running, "r-k4", 20_000)
  let known = support.read(running, id)
  let assert [attempt] = known.attempts
  let assert model.Undecodable(_) = attempt.failure.cause
  // A failed try's trigger is the expectation's, the request; the
  // record's one attempt is the first try, whose number named its run
  // (`payout_agent.run_id("r-k4", 0)`).
  assert attempt.trigger == vocabulary.Trigger("request", "r-k4")
  let received = vocabulary.received(attempt.failure.reads)
  assert list.map(received, fn(ref) { ref.kind })
    == [domain.read_order, domain.read_dispute, domain.read_history]
  list.each(received, fn(ref) {
    assert model.digest(kept(running, ref)) == ref.revision
  })
  let assert RunAction(run: fresh, ..) = known.recommendation.explanation
  assert fresh == run.id_to_string(payout_agent.run_id("r-k4", 1))
  assert known.recommendation.output.amount_cents == support.cents(8000)
  let assert True = support.eventually(10_000, fn() { finished(running) != [] })
  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  // The failed try delivered the job again without a counted attempt.
  assert agent_job.attempt == 1
}

/// Every run of a request's agent fails, and the request's payout is
/// expected for a second and a half, which is before its tries are spent.
/// Each failed run is an attempt on the record and a delivery again; at
/// the deadline the record lapses with its attempts and the seller is told
/// nothing was paid. The job is still being delivered, so its next
/// delivery finds the record ended and completes it without another run.
/// The review shows the request as lapsed.
pub fn a_request_whose_runs_keep_failing_lapses_at_its_deadline_test() {
  use running <- support.with_app("lapses", fn(s) {
    app.Settings(
      ..s,
      expected_for: duration.milliseconds(1500),
      model_fault: fn() { True },
    )
  })
  requested(running, "r-k5", "O-7105")
  let key = support.payout_key("r-k5")
  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "expired"
  assert !told.from_agent
  assert told.message
    == "Dora, your request was not decided in time; nothing was paid."

  let assert decisions.NotBegun(pending) = record(running, "r-k5")
  assert pending.ended == Some(ending.DeadlinePassed)
  let assert [first, ..] = pending.attempts
  let assert model.Declined(_) = first.failure.cause
  assert db.occurrence_of(running.db, "r-k5") == Ok(None)
  let assert True = support.eventually(15_000, fn() { finished(running) != [] })
  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded

  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  let summary = review.summary(records)
  let assert [lapsed] = summary.without_payout
  assert lapsed.request == "r-k5"
  assert lapsed.attempts == list.length(pending.attempts)
  assert lapsed.last == Some(model.describe(first.failure.cause))
  assert lapsed.ended == Some(ending.DeadlinePassed)
  assert summary.coverage.lapsed_before == 1
  assert summary.coverage.still_expected == 0
}

/// The model reads the request's order, but another order's dispute, which
/// the seller won, and another seller's history, which has a chargeback.
/// Neither is a read about the request, so the recommendation reports no
/// signal: the policy does not let the payout proceed as one whose dispute
/// the seller won, and asks finance. The reads on the record are what the
/// model read.
pub fn reads_about_another_order_give_the_request_no_signal_test() {
  use running <- support.with_app("elsewhere", fn(s) {
    app.Settings(
      ..s,
      script: payout_agent.Misreads(order: "O-7107", seller: "erin"),
    )
  })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7107",
      status: domain.won_by_seller,
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let assert Ok(Nil) = db.put_seller(running.db, "erin", 0)
  let assert Ok(Nil) = db.add_chargeback(running.db, "erin", 10)
  let id = support.ask(running, "r-k7", "O-7106", "partial", 8000)
  let known = support.read(running, id)
  assert list.map(vocabulary.received(known.recommendation.reads), fn(ref) {
      #(ref.kind, ref.id)
    })
    == [
      #(domain.read_order, "{\"order\":\"O-7106\"}"),
      #(domain.read_dispute, "{\"order\":\"O-7107\"}"),
      #(domain.read_history, "{\"seller\":\"erin\"}"),
    ]
  // The model proposed what the dispute it read owed.
  assert known.recommendation.output.amount_cents == support.cents(4000)
  assert known.recommendation.signals == []
  assert fact.get(known.recommendation.signals, domain.dispute_for_seller())
    == Error(Nil)
  assert fact.get(known.recommendation.signals, domain.recent_chargeback())
    == Error(Nil)
  let assert occurrence.Awaiting(_) = known.status
}

/// A read tool as the application declared it before its reads were
/// derived from the run: it captured what it read as evidence under the
/// bare id, and returned an envelope naming that evidence around the
/// content, replayable after a crash.
fn enveloped(
  definition: tool.Definition(input, output),
  id: fn(input) -> String,
) -> tool.Tool(Session) {
  let name = tool.name(definition)
  tool.define(
    name,
    "As the earlier version declared it.",
    tool.input_codec(definition),
    {
      use evidence <- codec.field(
        "evidence",
        codec.list(codec.string()),
        get: fn(e: #(List(String), String)) { e.0 },
      )
      use content <- codec.field(
        "content",
        codec.string(),
        get: fn(e: #(List(String), String)) { e.1 },
      )
      codec.success(#(evidence, content))
    },
  )
  |> tool.bind(
    fn(session: Session, _call, input) {
      let argument = id(input)
      use content <- result.map(
        model.capture(db.evidence(), session.db, name:, argument:, fetch: fn() {
          reads.fetch(session.db, name, argument)
        }),
      )
      let evidence = model.reference(name:, argument:, content:)
      #([json.to_string(wire.ref(evidence))], content)
    },
    tool.Explain,
  )
  |> tool.with_replay(3)
}

fn enveloping() -> List(tool.Tool(Session)) {
  [
    enveloped(domain.order_read(), fn(q: OrderQuery) { q.order }),
    enveloped(domain.dispute_read(), fn(q: OrderQuery) { q.order }),
    enveloped(domain.history_read(), fn(q: domain.SellerQuery) { q.seller }),
    payout_agent.propose_tool(),
  ]
}

/// A run from before this version handed its proposal over and was not
/// filed yet: its read results are envelopes, not the values the deployed
/// tools return. The reads its model received stay what the run recorded,
/// but the request's signals cannot be read from them, so the call is not
/// filed. The record keeps one failed attempt that names the read and
/// holds the reads as recorded, the job fails, and the request's second
/// run, with the deployed tools, files a payout whose every read is the
/// tool's value and whose signals come from them.
pub fn a_run_whose_reads_are_envelopes_is_a_failed_attempt_and_a_fresh_run_files_test() {
  use running <- support.with_app("enveloped", fn(s) { s })
  let order = "O-7108"
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-k8", order)
  let assert Ok(earlier) =
    payout_agent.build(
      payout_agent.recommender_id,
      payout_agent.Careful,
      fn() { False },
      enveloping,
    )
  let session =
    Session(
      request: request.id,
      seller: request.seller,
      db: running.db,
      settled: None,
    )
  let assert Ok(payout_agent.HandedOver(snapshot:, ..)) =
    payout_agent.drive(
      running.deps.runs,
      earlier,
      session,
      id: payout_agent.run_id(request.id, 0),
      prompt: payout_agent.prompt(request),
      within: duration.seconds(10),
    )
  // Its dispute read is an envelope around the dispute.
  let assert Ok(run.Succeeded(content: enveloped_dispute)) =
    list.find_map(snapshot.actions, fn(a) {
      case a.call.name == domain.read_dispute {
        True -> Ok(a.state)
        False -> Error(Nil)
      }
    })
  assert string.starts_with(enveloped_dispute, "{\"evidence\":[")

  // The filing job finds the ended run, fails, and is delivered again.
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let assert Ok(id) = app.occurrence_of(running, "r-k8", 20_000)
  let known = support.read(running, id)
  let assert [attempt] = known.attempts
  let assert model.ReadFailed(read:, ..) = attempt.failure.cause
  assert read == domain.read_order
  // A failed try's trigger is the expectation's, the request; the
  // record's one attempt is the first try, whose number named its run
  // (`payout_agent.run_id("r-k8", 0)`).
  assert attempt.trigger == vocabulary.Trigger("request", "r-k8")
  // The failed attempt holds the reads as the run recorded them.
  let before = vocabulary.received(attempt.failure.reads)
  assert list.map(before, fn(ref) { ref.kind })
    == [domain.read_order, domain.read_dispute, domain.read_history]
  let assert [_, dispute_before, _] = before
  assert kept(running, dispute_before) == enveloped_dispute

  // The payout is the second run's, read with the deployed tools.
  let assert RunAction(run: fresh, ..) = known.recommendation.explanation
  assert fresh == run.id_to_string(payout_agent.run_id("r-k8", 1))
  assert known.recommendation.output.amount_cents == support.cents(8000)
  assert fact.get(known.recommendation.signals, domain.dispute_for_seller())
    == Ok(False)
  assert fact.get(known.recommendation.signals, domain.recent_chargeback())
    == Ok(False)
  let assert [_, dispute, _] = vocabulary.received(known.recommendation.reads)
  let assert Ok(read) =
    codec.decode_json(domain.dispute_codec(), kept(running, dispute))
  assert read.seller_owed_cents == 8000
  let assert True = support.eventually(10_000, fn() { finished(running) != [] })
  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  // The failed try delivered the job again without a counted attempt.
  assert agent_job.attempt == 1
}

/// Every run of a request's agent fails, and the request allows three
/// tries, spent well before its deadline. Each failed run is an attempt on
/// the record and a delivery again, which Grind does not count; the third
/// failure gives the request up, with that failure. The seller is told at
/// once, not at the deadline, that no payout could be proposed, and the job
/// is done. The review shows the request as given up.
pub fn a_request_whose_tries_are_spent_is_given_up_test() {
  use running <- support.with_app("spent", fn(s) {
    app.Settings(
      ..s,
      expected_for: duration.seconds(60),
      tries: 3,
      model_fault: fn() { True },
    )
  })
  requested(running, "r-k9", "O-7109")
  let key = support.payout_key("r-k9")
  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "not_proposed"
  assert !told.from_agent
  assert told.message
    == "Dora, we could not prepare a payout for your request; nothing was paid."
  let assert decisions.NotBegun(pending) = record(running, "r-k9")
  let assert [_, _, last] = pending.attempts
  assert pending.ended == Some(ending.GaveUp(last.failure))
  assert db.occurrence_of(running.db, "r-k9") == Ok(None)
  let assert True = support.eventually(10_000, fn() { finished(running) != [] })
  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  assert agent_job.attempt == 1

  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  let summary = review.summary(records)
  let assert [given_up] = summary.without_payout
  assert given_up.attempts == 3
  assert given_up.ended == Some(ending.GaveUp(last.failure))
  assert summary.coverage.gave_up_before == 1
}

/// A request's agent job ends for good before its tries are spent: it has
/// been delivered again as often as its snooze limit allows, and this
/// delivery's run fails too. The delivery abandons the request's key, with
/// why the job ended, and the job is discarded; the key does not wait for
/// its deadline, and the seller is told at once that no payout could be
/// proposed. The request was expected without a job, so only this delivery
/// runs.
pub fn a_request_whose_job_ends_for_good_is_abandoned_test() {
  use running <- support.with_app("job_ends", fn(s) {
    app.Settings(..s, model_fault: fn() { True })
  })
  let order = "O-7110"
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-k10", order)
  let assert Ok(db.Recorded) = db.put_request(running.db, request, world.fiona)
  let key = support.payout_key(request.id)
  let assert Ok(decisions.Open(_)) =
    decisions_postgres.transaction(running.deps.pool, decisions.expect(
      app.payout_desk(running),
      _,
      key:,
      expectation: decisions.expectation(
        trigger: vocabulary.Trigger("request", request.id),
        about: vocabulary.Subject("seller", request.seller),
        recommend_by: decisions.Within(duration.hours(48)),
        tries: running.deps.tries,
      ),
    ))

  let at_the_limit =
    testing.context(job_id: 1, attempt: 1)
    |> testing.with_snooze_count(jobs.agent_snooze_limit)
    |> testing.with_connection(running.db)
  let assert Ok(worker.Discarded(reason)) =
    testing.perform_with(jobs.agent_worker(running.deps), at_the_limit, "r-k10")
  assert string.starts_with(reason, "delivered again 100 times")

  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "not_proposed"
  assert told.message
    == "Dora, we could not prepare a payout for your request; nothing was paid."
  let assert decisions.NotBegun(pending) = record(running, "r-k10")
  let assert [_] = pending.attempts
  let assert Some(ending.Abandoned(why)) = pending.ended
  assert string.contains(why, "the agent job ended: delivered again")
  assert db.occurrence_of(running.db, "r-k10") == Ok(None)
}
