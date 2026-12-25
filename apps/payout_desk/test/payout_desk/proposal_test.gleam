//// A payout is for its request. The agent's proposal holds an amount and a
//// reason, and the application writes the payout's seller and order from
//// the request, whose order and seller the policy's signals are about. A
//// call that names a seller or an order, as the earlier version's did, is
//// never filed: Fabric refuses it under the deployed definition, and one an
//// earlier run handed over is a failed attempt followed by a fresh run. A
//// payout filed while proposals named their own seller and order still
//// opens and exports, and is released only when it is for its request.

import decisions
import decisions/ending
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{Agent, Approve}
import decisions_postgres
import fabric
import fabric/run
import fabric/tool
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/duration
import json/blueprint/codec
import payout_desk/agent.{type Session, Session} as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/desk_tools.{OpenRequest, QueueRequest, VerdictRequest}
import payout_desk/domain.{Payout, Request}
import payout_desk/review
import payout_desk/world
import relay/client as mcp
import relay/content
import support

/// The recommender version whose proposal named the payout's seller and
/// order.
const earlier = Agent(kind: "payout_support", version: "2")

/// How a run ended that handed `arguments` over as its proposal.
fn handed_over(arguments: String) -> run.Outcome(domain.Reply) {
  run.HandedOver(
    action: run.ActionRef(
      run: payout_agent.run_id("r-p0", 0),
      id: run.ActionId(turn: 2, call_id: "p1"),
    ),
    tool: payout_agent.propose,
    arguments_json: arguments,
    reason: "",
  )
}

pub fn the_proposal_has_no_field_for_a_seller_or_an_order_test() {
  let assert Ok(schema) =
    codec.schema_json(tool.input_codec(payout_agent.propose_definition()))
  assert string.contains(schema, "\"amount_cents\"")
  assert string.contains(schema, "\"reason\"")
  assert !string.contains(schema, "seller")
  assert !string.contains(schema, "order")
  assert payout_agent.recommender_id != earlier
}

pub fn a_handed_over_proposal_is_a_payout_for_its_request_test() {
  let request =
    Request(id: "r-p0", seller: "dora", order: "O-9000", text: "please")
  assert payout_agent.proposed(
      request,
      handed_over("{\"amount_cents\":4000,\"reason\":\"dispute correction\"}"),
    )
    == Ok(Payout(
      seller: "dora",
      order: "O-9000",
      amount_cents: support.cents(4000),
      reason: "dispute correction",
    ))
  // A call that names an order or a seller is not a proposal, whichever it
  // names: another order, another seller, or the request's own.
  list.each(
    [#("dora", "O-9999"), #("erin", "O-9000"), #("dora", "O-9000")],
    fn(named) {
      let assert Ok(arguments) =
        codec.encode_json(
          domain.payout_codec(),
          Payout(
            seller: named.0,
            order: named.1,
            amount_cents: support.cents(4000),
            reason: "dispute correction",
          ),
        )
      let assert Error(model.Undecodable(_)) =
        payout_agent.proposed(request, handed_over(arguments))
    },
  )
}

/// The agent's tools with the proposal as version 2 declared it: a whole
/// payout, its seller and order included. Fabric checks a call's arguments
/// against this definition before the policy hands the call over.
fn proposing_a_whole_payout() -> List(tool.Tool(Session)) {
  payout_agent.tools_with(
    dispute: payout_agent.dispute_tool(),
    propose: tool.bind(
      tool.define(
        payout_agent.propose,
        "Propose a payout to the seller.",
        domain.payout_codec(),
        domain.truth_codec(),
      ),
      fn(_session: Session, _call, _payout) { Error(Nil) },
      fn(_) { tool.Explain("a payout is decided by finance") },
    ),
  )
}

/// Dora's request about `order`, whose dispute she won and which owes her
/// 40.00: a payout the policy lets proceed by itself. A version 2 run reads
/// about the request and hands over a proposal naming `named_order` and
/// `named_seller`, and its filing job is delivered once a later version is
/// deployed. Returns the request's occurrence, once it is paid.
fn handed_over_naming(
  running: App,
  request_id: String,
  order: String,
  named_order: String,
  named_seller: String,
) -> String {
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order:,
      status: domain.won_by_seller,
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let request = world.request(request_id, order)
  let assert Ok(naming) =
    payout_agent.build(
      earlier,
      payout_agent.Names(order: named_order, seller: named_seller),
      fn() { False },
      proposing_a_whole_payout,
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
      naming,
      session,
      id: payout_agent.run_id(request.id, 0),
      prompt: payout_agent.prompt(request),
      within: duration.seconds(10),
    )
  // The call it handed over names the other order and seller.
  let assert run.Finished(run.HandedOver(arguments_json:, ..)) = snapshot.status
  assert codec.decode_json(domain.payout_codec(), arguments_json)
    == Ok(Payout(
      seller: named_seller,
      order: named_order,
      amount_cents: support.cents(4000),
      reason: "dispute correction",
    ))

  let assert Ok(Nil) = app.request(running, request, requested_by: world.fiona)
  let assert Ok(id) = app.occurrence_of(running, request_id, 20_000)
  // The call was not filed: it is a failed attempt, and the payout is the
  // request's second run's, for the request's order and seller.
  let known = support.read(running, id)
  let assert [attempt] = known.attempts
  let assert model.Undecodable(_) = attempt.failure.cause
  // A failed try's trigger is the expectation's, the request; the
  // record's one attempt is the first try, whose number named its run
  // (`payout_agent.run_id(request_id, 0)`).
  assert attempt.trigger == vocabulary.Trigger("request", request_id)
  assert known.recommendation.by == payout_agent.recommender_id
  assert known.recommendation.output
    == Payout(
      seller: world.dora,
      order:,
      amount_cents: support.cents(4000),
      reason: "dispute correction",
    )
  assert known.subject.id == world.dora
  // It proceeds by itself, and what is paid is the request's.
  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "paid"
  let assert occurrence.Released(key:, ..) = support.read(running, id).status
  let assert Ok(instruction) = db.instruction(running.db, key)
  assert #(instruction.seller, instruction.order, instruction.amount_cents)
    == #(world.dora, order, 4000)
  assert db.instructions_of(running.db, id) == Ok(1)
  id
}

/// The request is about an order whose dispute the seller won, so its
/// signals let a small payout proceed without a person. The model proposes
/// the payout for another order.
pub fn a_proposal_for_another_order_is_never_filed_test() {
  use running <- support.with_app("another_order", fn(s) { s })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9102",
      status: "partial",
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let _ = handed_over_naming(running, "r-p1", "O-9101", "O-9102", world.dora)
  // No record is about the other order, and nothing was paid for it.
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  assert list.map(review.begun(records), fn(known) {
      known.recommendation.output.order
    })
    == ["O-9101"]
  assert db.balance(running.db, world.dora) == Ok(#(200_000 - 4000, 0))
}

/// The same request, and the model proposes the payout to another seller.
pub fn a_proposal_for_another_seller_is_never_filed_test() {
  use running <- support.with_app("another_seller", fn(s) { s })
  let assert Ok(Nil) = db.put_seller(running.db, "erin", 100_000)
  let _ = handed_over_naming(running, "r-p2", "O-9201", "O-9201", "erin")
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  assert list.map(review.begun(records), fn(known) {
      known.recommendation.output.seller
    })
    == [world.dora]
  // Erin's balance is untouched; Dora's paid her payout.
  assert db.balance(running.db, "erin") == Ok(#(100_000, 0))
  assert db.balance(running.db, world.dora) == Ok(#(200_000 - 4000, 0))
}

/// The deployed agent's model names another order and seller in its
/// proposal. The deployed definition has no such field, so Fabric refuses
/// the call before the policy sees it: nothing is handed over, nothing is
/// filed, each run that answers instead is a failed attempt, and the
/// request ends at its deadline with nothing paid.
pub fn the_deployed_proposal_refuses_a_named_order_and_seller_test() {
  use running <- support.with_app("names", fn(s) {
    app.Settings(
      ..s,
      expected_for: duration.milliseconds(1500),
      script: payout_agent.Names(order: "O-9302", seller: "erin"),
    )
  })
  let assert Ok(Nil) = db.put_seller(running.db, "erin", 100_000)
  list.each(["O-9301", "O-9302"], fn(order) {
    let assert Ok(Nil) =
      world.disputed(
        running.db,
        order:,
        status: domain.won_by_seller,
        owed_cents: 4000,
        fee_cents: 1000,
      )
  })
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-p3", "O-9301"),
      requested_by: world.fiona,
    )
  let key = support.payout_key("r-p3")
  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "expired"
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key:,
    ))
  assert pending.ended == Some(ending.DeadlinePassed)
  assert db.occurrence_of(running.db, "r-p3") == Ok(None)
  assert db.balance(running.db, "erin") == Ok(#(100_000, 0))
  assert db.balance(running.db, world.dora) == Ok(#(200_000, 0))
  let session =
    Session(request: "r-p3", seller: world.dora, db: running.db, settled: None)
  let assert Ok(handle) =
    fabric.open(
      running.deps.runs,
      running.deps.agent,
      session,
      payout_agent.run_id("r-p3", 0),
    )
  let assert Ok(snapshot) = fabric.snapshot(handle)
  // Its run made the call once, Fabric refused the arguments, and the run
  // ended with an answer: there was no handover to file.
  assert list.filter_map(snapshot.actions, fn(action) {
      case action.call.name == payout_agent.propose {
        True -> Ok(action.state)
        False -> Error(Nil)
      }
    })
    == [run.InvalidArguments("$: unknown field")]
  let assert run.Finished(run.Completed(_)) = snapshot.status
  // Each such run is a failed attempt, and none of them filed anything.
  assert pending.attempts != []
  list.each(pending.attempts, fn(attempt) {
    let assert model.Declined(detail) = attempt.failure.cause
    assert string.starts_with(detail, "the run answered without proposing: ")
  })
}

/// Two payouts filed by version 2, whose proposal named the payout's own
/// seller and order: one for its request, one for another order than its
/// request's. Both keep decoding: finance opens each card over MCP and sees
/// the payout as it was proposed, and both export. Approved, the first is
/// paid; the release of the second is refused, since it is not for its
/// request, and writes no instruction.
pub fn a_payout_filed_by_the_earlier_version_opens_exports_and_pays_only_its_request_test() {
  use running <- support.with_app("earlier_version", fn(s) { s })
  list.each(["O-9401", "O-9402", "O-9403"], fn(order) {
    let assert Ok(Nil) =
      world.disputed(
        running.db,
        order:,
        status: "partial",
        owed_cents: 8000,
        fee_cents: 2000,
      )
  })
  let payout = fn(order) {
    Payout(
      seller: world.dora,
      order:,
      amount_cents: support.cents(8000),
      reason: "dispute correction",
    )
  }
  let own =
    support.filed_before(
      running,
      world.request("r-p4", "O-9401"),
      payout("O-9401"),
      by: earlier,
    )
  let other =
    support.filed_before(
      running,
      world.request("r-p5", "O-9402"),
      payout("O-9403"),
      by: earlier,
    )

  let bia = support.desk(running, "bia")
  let shown = fn(id) {
    let assert Ok(mcp.Succeeded(card, _)) =
      mcp.call(bia, desk_tools.open_definition(), OpenRequest(id))
    assert card.recommendation.by == earlier
    assert list.length(card.pulled) == 3
    #(card.recommendation.output, card.standing)
  }
  assert shown(own) == #(payout("O-9401"), payout("O-9401"))
  assert shown(other) == #(payout("O-9403"), payout("O-9403"))

  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  let #(examples, missing) = review.export(running.db, review.begun(records))
  assert missing == []
  assert list.length(examples) == 2

  let assert Ok(decisions.VerdictStands(_)) =
    support.decide(running, own, "bia", Approve)
  let assert Some(told) = support.told(running, own, 20_000)
  assert told.outcome == "paid"
  let assert Ok(decisions.VerdictRefused(
    refusal: decisions.ToolRefused(reason:),
    ..,
  )) = support.decide(running, other, "bia", Approve)
  assert reason
    == "the payout is for order O-9403 of seller dora, and its request for order O-9402 of seller dora"
  let assert occurrence.Awaiting(_) = support.read(running, other).status
  assert db.instructions_of(running.db, other) == Ok(0)
  assert db.balance(running.db, world.dora) == Ok(#(200_000 - 8000, 0))
}

/// A payout the earlier version filed for its request's order, to another
/// seller than its request's. The guard checks the request's seller, and
/// the balance compared and the money paid would be the other seller's.
/// Approved, its release is refused: no instruction, and neither balance
/// moves.
pub fn an_earlier_versions_payout_to_another_seller_is_refused_at_release_test() {
  use running <- support.with_app("earlier_seller", fn(s) { s })
  let assert Ok(Nil) = db.put_seller(running.db, "erin", 100_000)
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9501",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let id =
    support.filed_before(
      running,
      world.request("r-p6", "O-9501"),
      Payout(
        seller: "erin",
        order: "O-9501",
        amount_cents: support.cents(8000),
        reason: "dispute correction",
      ),
      by: earlier,
    )
  let assert Ok(decisions.VerdictRefused(
    refusal: decisions.ToolRefused(reason:),
    ..,
  )) = support.decide(running, id, "bia", Approve)
  assert reason
    == "the payout is for order O-9501 of seller erin, and its request for order O-9501 of seller dora"
  let assert occurrence.Awaiting(_) = support.read(running, id).status
  assert db.instructions_of(running.db, id) == Ok(0)
  assert db.balance(running.db, "erin") == Ok(#(100_000, 0))
  assert db.balance(running.db, world.dora) == Ok(#(200_000, 0))
}

fn text(blocks: List(content.ContentBlock)) -> String {
  list.filter_map(blocks, fn(block) {
    case block {
      content.TextContent(text:, ..) -> Ok(text)
      _ -> Error(Nil)
    }
  })
  |> string.join(" ")
}

/// Finance is shown that a waiting payout is not for its request before
/// anyone approves it: its row in the queue and its card both say why, and
/// a payout that is for its request carries no mark. Finance rejects it,
/// and the seller is told it was rejected, with finance's reason.
pub fn a_payout_not_for_its_request_is_marked_for_finance_and_rejected_test() {
  use running <- support.with_app("marked", fn(s) { s })
  list.each(["O-9601", "O-9602", "O-9603"], fn(order) {
    let assert Ok(Nil) =
      world.disputed(
        running.db,
        order:,
        status: "partial",
        owed_cents: 8000,
        fee_cents: 2000,
      )
  })
  let payout = fn(order) {
    Payout(
      seller: world.dora,
      order:,
      amount_cents: support.cents(8000),
      reason: "dispute correction",
    )
  }
  let own =
    support.filed_before(
      running,
      world.request("r-p7", "O-9601"),
      payout("O-9601"),
      by: earlier,
    )
  let other =
    support.filed_before(
      running,
      world.request("r-p8", "O-9602"),
      payout("O-9603"),
      by: earlier,
    )
  let why =
    "the payout is for order O-9603 of seller dora, and its request for order O-9602 of seller dora"

  let bia = support.desk(running, "bia")
  let assert Ok(mcp.Succeeded(queue, _)) =
    mcp.call(bia, desk_tools.queue_definition(), QueueRequest(10))
  assert list.map(queue.payouts, fn(q) { #(q.occurrence, q.not_for_request) })
    |> list.sort(fn(a, b) { string.compare(a.0, b.0) })
    == list.sort([#(own, None), #(other, Some(why))], fn(a, b) {
      string.compare(a.0, b.0)
    })

  let assert Ok(mcp.Succeeded(_, said)) =
    mcp.call(bia, desk_tools.open_definition(), OpenRequest(own))
  assert !string.contains(text(said), "not for its request")
  let assert Ok(mcp.Succeeded(card, said)) =
    mcp.call(bia, desk_tools.open_definition(), OpenRequest(other))
  assert card.standing == payout("O-9603")
  assert string.contains(
    text(said),
    "This payout is not for its request: "
      <> why
      <> ". Its release would be refused; reject it.",
  )

  let assert Ok(mcp.Succeeded(decided, _)) =
    mcp.call(
      bia,
      desk_tools.decide_definition(),
      VerdictRequest(
        other,
        card.seen,
        "reject",
        None,
        Some("not_for_request"),
        Some("it names another order than the request"),
      ),
    )
  assert decided.status == "rejected"
  let assert Some(told) = support.told(running, other, 20_000)
  assert told.outcome == "rejected"
  assert told.message
    == "Dora, finance did not approve the payout: it names another order than the request."
  assert db.instructions_of(running.db, other) == Ok(0)
}
