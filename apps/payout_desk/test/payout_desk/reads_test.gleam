//// What a handed-over call reports as the reads its model received: each
//// read once, and no read at two contents.

import decisions/model
import decisions/vocabulary
import decisions/wire
import fabric/model as fabric_model
import fabric/run
import gleam/json
import gleam/option.{None}
import json/blueprint/codec
import payout_desk/agent as payout_agent
import payout_desk/domain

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
