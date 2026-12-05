//// What a handed-over call's recommendation carries as the reads its model
//// received: each read once, named by its tool and its question as
//// canonical JSON, with its content kept as evidence, and no read at two
//// contents. The reads are declared with `tool.read`, so a model that asks
//// one question twice is answered from its first read. A call that cannot
//// be filed, because its model received two contents for one read or its
//// arguments are not a payout, is kept on the request's record as a failed
//// attempt, once, and the request is not driven again.

import decisions
import decisions/model
import decisions/vocabulary.{type Ref}
import decisions_fabric
import decisions_postgres
import fabric
import fabric/run
import fabric/tool
import gleam/erlang/process.{type Subject}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/duration
import grind/admin
import grind/job
import grind/worker
import json/blueprint/codec
import payout_desk/agent.{type Session, Session} as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/domain.{type OrderQuery, OrderQuery}
import payout_desk/jobs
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
      key: jobs.request_key(request),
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

/// An agent whose dispute read is not declared a read (`asked_every_time`)
/// reads the dispute twice while it changes between the model's turns, so
/// its run holds two contents for one read. The call is not filed: the
/// record keeps one failed attempt that names the read, the job completes,
/// and a delivery after that neither records it again nor drives another
/// run.
pub fn a_call_with_a_read_at_two_contents_is_a_failed_attempt_test() {
  let turns = process.new_subject()
  use running <- support.with_app("contradicted", fn(s) {
    app.Settings(
      ..s,
      script: payout_agent.Rereads,
      tools: asked_every_time,
      model_fault: fn() {
        process.call(turns, 10_000, fn(turn) { turn })
        False
      },
    )
  })
  let order = "O-7102"
  requested(running, "r-k2", order)
  // Three turns: the reads, the dispute read again, the proposal.
  let answered =
    changing(running, turns, order, 0, fn() { finished(running) != [] })
  assert answered == 3

  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  let assert decisions.NotBegun(pending) = record(running, "r-k2")
  let assert [attempt] = pending.attempts
  assert attempt.failure.cause
    == model.Contradicted(
      read: domain.read_dispute,
      argument: dispute_argument(order),
    )
  assert attempt.failure.reads == vocabulary.no_reads
  assert attempt.trigger.kind == "tool_call"
  assert string.contains(
    attempt.trigger.id,
    run.id_to_string(payout_agent.run_id("r-k2", 0)),
  )
  assert db.occurrence_of(running.db, "r-k2") == Ok(None)

  // Delivered again, twice at once: nothing more is recorded, and no model
  // is called (a call would wait on `turns`).
  let again =
    support.race(2, fn(_) { jobs.propose(running.deps, running.db, "r-k2") })
  assert list.all(again, fn(response) {
    case response {
      worker.Succeeded(_) -> True
      _ -> False
    }
  })
  let assert decisions.NotBegun(pending) = record(running, "r-k2")
  assert list.length(pending.attempts) == 1
  assert process.receive(turns, 300) == Error(Nil)

  // A delivery delayed before its own record write appends a later failure.
  // The unfiled call's attempt is no longer the last one, and the request
  // is still not driven again.
  let assert Ok(_) =
    decisions_postgres.transaction(running.deps.pool, decisions.record_failure(
      app.payout_desk(running),
      _,
      key: jobs.request_key("r-k2"),
      trigger: vocabulary.Trigger("request", "r-k2"),
      about: vocabulary.Subject("seller", world.request("r-k2", order).seller),
      failure: model.failure(model.Declined("a stopped run, recorded late")),
    ))
  let assert worker.Succeeded(_) =
    jobs.propose(running.deps, running.db, "r-k2")
  let assert decisions.NotBegun(pending) = record(running, "r-k2")
  assert list.length(pending.attempts) == 2
  assert process.receive(turns, 300) == Error(Nil)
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

/// A run handed over a call whose arguments are not a payout: its agent
/// version proposed with the seller alone, and the filing job is delivered
/// after the version deployed now replaced it. The call is not filed, and
/// the job does not fail and retry: the record keeps one failed attempt
/// with the cause `Undecodable` and the reads the model received, their
/// content kept as evidence, and the job completes. A delivery after that
/// records nothing more and calls no model.
pub fn a_call_that_is_not_a_payout_is_a_failed_attempt_test() {
  let calls = process.new_subject()
  use running <- support.with_app("undecodable", fn(s) {
    app.Settings(..s, model_fault: fn() {
      process.send(calls, Nil)
      False
    })
  })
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

  // The filing job finds the ended run.
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let assert True = support.eventually(15_000, fn() { finished(running) != [] })
  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  assert agent_job.attempt == 1
  let assert decisions.NotBegun(pending) = record(running, "r-k4")
  let assert [attempt] = pending.attempts
  let assert model.Undecodable(_) = attempt.failure.cause
  assert attempt.trigger.kind == "tool_call"
  assert string.contains(
    attempt.trigger.id,
    run.id_to_string(payout_agent.run_id("r-k4", 0)),
  )
  let received = vocabulary.received(attempt.failure.reads)
  assert list.map(received, fn(ref) { ref.kind })
    == [domain.read_order, domain.read_dispute, domain.read_history]
  list.each(received, fn(ref) {
    assert model.digest(kept(running, ref)) == ref.revision
  })
  assert db.occurrence_of(running.db, "r-k4") == Ok(None)

  // Delivered again, twice at once, and once more after a later failure:
  // one attempt of the call, and the deployed agent's model is never
  // called.
  let again =
    support.race(2, fn(_) { jobs.propose(running.deps, running.db, "r-k4") })
  assert list.all(again, fn(response) {
    case response {
      worker.Succeeded(_) -> True
      _ -> False
    }
  })
  let assert decisions.NotBegun(pending) = record(running, "r-k4")
  assert list.length(pending.attempts) == 1
  let assert Ok(_) =
    decisions_postgres.transaction(running.deps.pool, decisions.record_failure(
      app.payout_desk(running),
      _,
      key: jobs.request_key("r-k4"),
      trigger: vocabulary.Trigger("request", "r-k4"),
      about: vocabulary.Subject("seller", world.dora),
      failure: model.failure(model.Declined("a stopped run, recorded late")),
    ))
  let assert worker.Succeeded(_) =
    jobs.propose(running.deps, running.db, "r-k4")
  let assert decisions.NotBegun(pending) = record(running, "r-k4")
  assert list.length(pending.attempts) == 2
  assert process.receive(calls, 300) == Error(Nil)
}
