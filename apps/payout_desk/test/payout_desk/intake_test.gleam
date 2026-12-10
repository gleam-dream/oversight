//// What a request must be to be taken, and what becomes of a run that
//// answers without proposing. A request is taken only for an order of its
//// own seller, since the policy's signals are read from that order's
//// dispute; a request row that names another seller's order all the same
//// gets no signal that its seller won. A run that ends with an answer and
//// no proposal is a failed attempt, followed by a fresh run.

import decisions
import decisions/ending
import decisions/fact
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{Subject, Trigger}
import decisions_postgres
import fabric
import fabric/run
import gleam/erlang/process
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import gleam/time/timestamp
import grind/admin
import grind/worker
import payout_desk/agent.{Session} as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/domain.{Dispute, Order, Request}
import payout_desk/jobs
import payout_desk/review
import payout_desk/world
import support

/// Erin, with an order of hers whose dispute she won, owing her 40.00.
fn erins_won_order(running: App, order: String) -> Nil {
  let assert Ok(Nil) = db.put_seller(running.db, "erin", 100_000)
  let assert Ok(Nil) =
    db.put_order(
      running.db,
      Order(id: order, seller: "erin", total_cents: 8000, status: "delivered"),
    )
  let assert Ok(Nil) =
    db.put_dispute(
      running.db,
      Dispute(
        order:,
        status: domain.won_by_seller,
        seller_owed_cents: 4000,
        fee_cents: 1000,
        note: "the buyer's claim was refused",
      ),
    )
  Nil
}

/// Whether anything was recorded, expected or queued for `request`.
fn taken(running: App, request: String) -> #(Bool, Bool, Int) {
  let recorded = result.is_ok(db.request(running.db, request))
  let expected =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request),
    ))
    |> result.is_ok
  let assert Ok(queued) =
    admin.list(
      running.jobs,
      admin.query(limit: 100) |> admin.in_queue(jobs.queue),
    )
  #(recorded, expected, list.length(queued))
}

/// Dora asks about an order Erin sold, whose dispute Erin won. The request
/// is refused, with a refusal that says why, and nothing is recorded,
/// expected or queued for it.
pub fn a_request_for_another_sellers_order_is_refused_test() {
  use running <- support.with_app("cross_seller", fn(s) { s })
  erins_won_order(running, "O-ERIN")
  let request =
    Request(id: "r-i1", seller: world.dora, order: "O-ERIN", text: "pay me")
  let refused = app.request(running, request, requested_by: world.fiona)
  assert refused
    == Error(jobs.OrderOfAnotherSeller(order: "O-ERIN", seller: world.dora))
  let assert Error(refusal) = refused
  assert jobs.describe_not_requested(refusal)
    == "order O-ERIN is not an order of seller dora"
  assert taken(running, "r-i1") == #(False, False, 0)
  assert db.balance(running.db, world.dora) == Ok(#(200_000, 0))
  // Erin's own request about it is taken.
  let assert Ok(Nil) =
    app.request(
      running,
      Request(id: "r-i2", seller: "erin", order: "O-ERIN", text: "pay me"),
      requested_by: world.fiona,
    )
  let assert #(True, True, _) = taken(running, "r-i2")
}

pub fn a_request_for_an_unknown_order_is_refused_test() {
  use running <- support.with_app("unknown_order", fn(s) { s })
  assert app.request(
      running,
      world.request("r-i3", "O-NONE"),
      requested_by: world.fiona,
    )
    == Error(jobs.UnknownOrder(order: "O-NONE"))
  assert taken(running, "r-i3") == #(False, False, 0)
  // A request id that is too long is refused before anything is read.
  assert app.request(
      running,
      world.request(string.repeat("r", jobs.max_request_id_bytes + 1), "O-NONE"),
      requested_by: world.fiona,
    )
    == Error(jobs.IdTooLong)
}

/// A request id that holds U+0000 names no record: the request is refused
/// before anything is written, so nothing is queued and its order is not
/// held. The same request under an id that is a key is taken.
pub fn a_request_id_that_is_no_key_is_refused_test() {
  use running <- support.with_app("nul_id", fn(s) { s })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-NUL",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Error(jobs.IdNotAKey(_)) =
    app.request(
      running,
      world.request("r-\u{0000}", "O-NUL"),
      requested_by: world.fiona,
    )
  let assert Ok(queued) =
    admin.list(
      running.jobs,
      admin.query(limit: 100) |> admin.in_queue(jobs.queue),
    )
  assert queued == []
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-i6", "O-NUL"),
      requested_by: world.fiona,
    )
  let assert #(True, True, _) = taken(running, "r-i6")
}

/// A request row that names another seller's order exists all the same,
/// written straight into the table as nothing in the application writes
/// it. Its agent reads Erin's order and her won dispute. The
/// recommendation does not report that the seller won, so the policy does
/// not let the payout proceed by itself: finance is asked.
pub fn a_request_row_for_another_sellers_order_gets_no_won_signal_test() {
  use running <- support.with_app("cross_row", fn(s) {
    // No consumers: the test delivers the agent job itself.
    app.Settings(..s, consumers: False)
  })
  erins_won_order(running, "O-ERIN2")
  let request =
    Request(id: "r-i4", seller: world.dora, order: "O-ERIN2", text: "pay me")
  let assert Ok(db.Recorded) = db.put_request(running.db, request, world.fiona)
  let closes = timestamp.add(timestamp.system_time(), duration.hours(1))
  let assert Ok(decisions.Open(_)) =
    decisions_postgres.transaction(running.deps.pool, fn(tx) {
      decisions.expect(
        app.payout_desk(running),
        tx,
        key: support.payout_key(request.id),
        expectation: decisions.expectation(
          trigger: Trigger("request", request.id),
          about: Subject("seller", request.seller),
          recommend_by: decisions.At(closes),
          tries: running.deps.tries,
        )
          |> decisions.decided_by(at: closes),
      )
    })
  let assert worker.Succeeded(id) =
    jobs.propose(running.deps, running.db, request.id)
  let known = support.read(running, id)
  // The model read Erin's order and proposed what her dispute owes.
  assert known.recommendation.output.amount_cents == support.cents(4000)
  assert fact.get(known.recommendation.signals, domain.dispute_for_seller())
    == Error(Nil)
  let assert occurrence.Awaiting(_) = known.status
  assert db.instructions_of(running.db, id) == Ok(0)
}

/// A model whose proposal Fabric refuses answers the seller without
/// proposing. Its run ends with that answer and nothing handed over. The
/// record keeps it as a failed attempt with the answer's text, the job is
/// delivered again, and the next delivery starts a fresh run; the request
/// ends at its deadline, with its attempts, and the review shows them.
pub fn a_run_that_answers_without_proposing_is_a_failed_attempt_test() {
  use running <- support.with_app("no_proposal", fn(s) {
    app.Settings(
      ..s,
      expected_for: duration.milliseconds(1500),
      script: payout_agent.Asks(cents: 0),
    )
  })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9801",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-i5", "O-9801"),
      requested_by: world.fiona,
    )
  let key = support.payout_key("r-i5")
  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "expired"
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key:,
    ))
  let assert [first, _, ..] = pending.attempts
  assert first.failure.cause
    == model.Declined(
      "the run answered without proposing: Dora, I could not confirm your payout yet; finance will follow up.",
    )
  assert first.trigger == Trigger("request", "r-i5")
  // The second attempt was a fresh run, which answered the same way.
  let session =
    Session(request: "r-i5", seller: world.dora, db: running.db, settled: None)
  let assert Ok(handle) =
    fabric.open(
      running.deps.runs,
      running.deps.agent,
      session,
      payout_agent.run_id("r-i5", 1),
    )
  let assert Ok(snapshot) = fabric.snapshot(handle)
  let assert run.Finished(run.Completed(_)) = snapshot.status
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  let assert [unpaid] = review.summary(records).without_payout
  assert unpaid.attempts == list.length(pending.attempts)
  assert unpaid.ended == Some(ending.DeadlinePassed)
  assert db.occurrence_of(running.db, "r-i5") == Ok(None)
}

/// A request is taken once per id. Sent again as it was, it is taken
/// again and changes nothing; sent with the same id for another order or
/// another seller, it is refused, and the request first taken stands.
pub fn a_resent_id_for_another_request_is_refused_test() {
  use running <- support.with_app("resent_id", fn(s) { s })
  erins_won_order(running, "O-ERIN3")
  let assert Ok(Nil) =
    db.put_order(
      running.db,
      Order(
        id: "O-ERIN4",
        seller: "erin",
        total_cents: 3000,
        status: "delivered",
      ),
    )
  let assert Ok(Nil) =
    db.put_order(
      running.db,
      Order(
        id: "O-DORA3",
        seller: world.dora,
        total_cents: 3000,
        status: "delivered",
      ),
    )
  let first =
    Request(id: "r-i6", seller: "erin", order: "O-ERIN3", text: "pay me")
  let assert Ok(Nil) = app.request(running, first, requested_by: world.fiona)
  assert app.request(running, first, requested_by: world.fiona) == Ok(Nil)
  let refused = Error(jobs.IdOfAnotherRequest(id: "r-i6"))
  assert app.request(
      running,
      Request(..first, order: "O-ERIN4"),
      requested_by: world.fiona,
    )
    == refused
  assert app.request(
      running,
      Request(..first, seller: world.dora, order: "O-DORA3"),
      requested_by: world.fiona,
    )
    == refused
  // Its id is what makes it another request, whatever order it names.
  assert app.request(
      running,
      Request(..first, order: "O-NONE"),
      requested_by: world.fiona,
    )
    == refused
  assert jobs.describe_not_requested(jobs.IdOfAnotherRequest(id: "r-i6"))
    == "request id r-i6 was already taken by another request"
  assert db.request(running.db, "r-i6") == Ok(#(first, world.fiona))
}

/// The request's first run has answered without proposing, and four
/// deliveries of its agent job race to settle that. A delivery that takes
/// its try after another settled the failure rightly drives the next run,
/// so the race that matters is between deliveries that hold the same try:
/// the test holds each at `before_failure`, after it took the try and
/// found the run answered and before it settles, and lets the four go once
/// all are there. The record holds one failed attempt for the try, not one
/// per delivery.
pub fn racing_deliveries_record_a_run_that_answered_once_test() {
  let held = process.new_subject()
  use running <- support.with_app("racing_answer", fn(s) {
    app.Settings(
      ..s,
      consumers: False,
      script: payout_agent.Asks(cents: 0),
      before_failure: fn() { process.call(held, 20_000, fn(go) { go }) },
    )
  })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9802",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-i7", "O-9802")
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  // The first run ends with its answer before any delivery reads it.
  let session =
    Session(request: "r-i7", seller: world.dora, db: running.db, settled: None)
  let assert Ok(payout_agent.Answered(_)) =
    payout_agent.drive(
      running.deps.runs,
      running.deps.agent,
      session,
      id: payout_agent.run_id("r-i7", 0),
      prompt: payout_agent.prompt(request),
      within: duration.seconds(10),
    )
  let responses = process.new_subject()
  list.each(list.repeat(Nil, 4), fn(_) {
    process.spawn(fn() {
      process.send(responses, jobs.propose(running.deps, running.db, "r-i7"))
    })
  })
  let waiting =
    list.map(list.repeat(Nil, 4), fn(_) {
      let assert Ok(go) = process.receive(held, 20_000)
      go
    })
  list.each(waiting, process.send(_, Nil))
  let answers =
    list.map(waiting, fn(_) {
      let assert Ok(response) = process.receive(responses, 20_000)
      response
    })
  // Each is delivered again, without a counted attempt, for try 2.
  assert support.count(answers, fn(answer) {
      case answer {
        worker.Snoozed(reason: "the try failed; try 2 is open", ..) -> True
        _ -> False
      }
    })
    == 4
  assert list.length(pending(running, "r-i7").attempts) == 1
}

/// The request's record, read in a transaction of its own.
fn pending(running: App, request: String) -> occurrence.Pending {
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request),
    ))
  pending
}

/// A request sent again as it was, by a node whose `expected_for` is
/// shorter, is taken and changes nothing: its deadline stays the one it was
/// first taken with, and no second expectation is written.
pub fn a_resent_request_keeps_its_deadline_test() {
  use running <- support.with_app("resent_deadline", fn(s) {
    app.Settings(..s, consumers: False)
  })
  erins_won_order(running, "O-ERIN5")
  let request =
    Request(id: "r-i8", seller: "erin", order: "O-ERIN5", text: "pay me")
  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let first = pending(running, "r-i8")
  let assert Some(_) = first.decide_by
  let sooner = jobs.Deps(..running.deps, expected_for: duration.minutes(1))
  assert jobs.request(sooner, request, requested_by: world.fiona) == Ok(Nil)
  let again = pending(running, "r-i8")
  assert again.recommend_by == first.recommend_by
  assert again.decide_by == first.decide_by
}

/// A request id that begins with a combining mark joins the last character
/// of the key's `payout:` prefix, so the request is read back from its key
/// by bytes, not characters. Its payout ends given up, and the follower
/// still finds the request: it frees the order and tells the seller.
pub fn a_request_id_that_begins_with_a_combining_mark_is_followed_test() {
  use running <- support.with_app("combining", fn(s) {
    app.Settings(..s, tries: 1, model_fault: fn() { True })
  })
  let id = "\u{0301}r-i9"
  assert jobs.request_of_key(support.payout_key(id)) == Ok(id)
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-COMB",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(running, world.request(id, "O-COMB"), requested_by: world.fiona)
  let key = decisions.key_to_string(support.payout_key(id))
  let assert Some(told) = support.told(running, key, 20_000)
  assert told.outcome == "not_proposed"
  // The order is free again.
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-i10", "O-COMB"),
      requested_by: world.fiona,
    )
}
