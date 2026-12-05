//// What a handed-over call reports as the reads its model received: each
//// read once, and no read at two contents. A call whose model received two
//// contents for one read is not filed: the request's record keeps it as a
//// failed attempt, once, and the request is not driven again.

import decisions
import decisions/model
import decisions/vocabulary
import decisions/wire
import decisions_postgres
import fabric/model as fabric_model
import fabric/run
import gleam/erlang/process.{type Subject}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None}
import gleam/string
import grind/admin
import grind/job
import grind/worker
import json/blueprint/codec
import payout_desk/agent as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/domain
import payout_desk/jobs
import payout_desk/world
import support

const order = "O-7001"

/// The record of a dispute read that answered `content`, as the read tool
/// leaves it on the run.
fn dispute_read(call_id: String, content: String) -> run.ActionRecord {
  let evidence =
    model.reference(name: domain.read_dispute, argument: order, content:)
  run.ActionRecord(
    id: run.ActionId(turn: 1, call_id:),
    call: fabric_model.tool_call(
      id: call_id,
      name: domain.read_dispute,
      arguments_json: "{}",
    ),
    state: run.Succeeded(
      content: json.to_string(
        json.object([
          #(
            "evidence",
            json.array([json.to_string(wire.ref(evidence))], json.string),
          ),
          #("content", json.string(content)),
        ]),
      ),
    ),
    approvals: [],
    child: None,
    replays: 0,
    recalled_from: None,
  )
}

fn handed() -> payout_agent.Handed {
  let assert Ok(arguments_json) =
    codec.encode_json(
      domain.payout_codec(),
      domain.Payout(
        seller: "dora",
        order:,
        amount_cents: 8000,
        reason: "partial",
      ),
    )
  payout_agent.Handed(
    action: run.ActionRef(
      run: run.new_id(),
      id: run.ActionId(turn: 2, call_id: "propose"),
    ),
    arguments_json:,
    by: payout_agent.recommender_id,
  )
}

/// A model that read one dispute twice and received the same content made
/// one read.
pub fn a_read_received_twice_with_one_content_is_one_read_test() {
  let assert Ok(recommendation) =
    payout_agent.recommendation(handed(), [
      dispute_read("first", "as it was"),
      dispute_read("second", "as it was"),
    ])
  assert vocabulary.received(recommendation.reads)
    == [
      model.reference(
        name: domain.read_dispute,
        argument: order,
        content: "as it was",
      ),
    ]
}

/// The read tools run outside any `model.run`, so nothing gives the run a
/// snapshot. A model that read one dispute twice while it changed received
/// two contents for one read, and its call is not a recommendation.
pub fn a_read_received_at_two_contents_is_contradicted_test() {
  let assert Error(failure) =
    payout_agent.recommendation(handed(), [
      dispute_read("first", "as it was"),
      dispute_read("second", "as it is now"),
    ])
  assert failure.cause
    == model.Contradicted(read: domain.read_dispute, argument: order)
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

/// The dispute changes between the model's turns, so its two reads of it
/// hold two contents. The call is not filed: the record keeps one failed
/// attempt that names the read, the job completes, and a delivery after
/// that neither records it again nor drives another run.
pub fn a_call_with_a_read_at_two_contents_is_a_failed_attempt_test() {
  let turns = process.new_subject()
  use running <- support.with_app("contradicted", fn(s) {
    app.Settings(..s, script: payout_agent.Rereads, model_fault: fn() {
      process.call(turns, 10_000, fn(turn) { turn })
      False
    })
  })
  let order = "O-7102"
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
      world.request("r-k2", order),
      requested_by: world.fiona,
    )
  // Three turns: the reads, the dispute read again, the proposal.
  let answered =
    changing(running, turns, order, 0, fn() { finished(running) != [] })
  assert answered == 3

  let assert [agent_job] = finished(running)
  assert agent_job.state == job.Succeeded
  let assert decisions.NotBegun(pending) = record(running, "r-k2")
  let assert [attempt] = pending.attempts
  assert attempt.failure.cause
    == model.Contradicted(read: domain.read_dispute, argument: order)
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
  // The contradicted attempt is no longer the last one, and the request is
  // still not driven again.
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
