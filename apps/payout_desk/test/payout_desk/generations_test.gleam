//// Records of two generations side by side. A payout admitted before the
//// reads were derived from the run named each read by a bare id (the order
//// or the seller) and kept its evidence under that reference; one admitted
//// since names it by its question as canonical JSON. Both keep reading,
//// exporting and replaying, and a card flags an input of either that
//// changed.

import decisions
import decisions/learning
import decisions/vocabulary.{type Ref, Approve}
import gleam/list
import gleam/option.{None, Some}
import gleam/order
import gleam/result
import gleam/string
import payout_desk/agent as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/desk_tools.{OpenRequest}
import payout_desk/domain
import payout_desk/review
import payout_desk/world
import relay/client as mcp
import support

/// A payout for `request` filed as the application did before the reads
/// were derived from the run (`support.filed_before`), for the request's
/// own seller and order.
fn admitted_before(running: App, request: domain.Request) -> String {
  support.filed_before(
    running,
    request,
    domain.Payout(
      seller: request.seller,
      order: request.order,
      amount_cents: support.cents(8000),
      reason: "dispute correction",
    ),
    by: payout_agent.recommender_id,
  )
}

fn read_refs(running: App, id: String) -> List(Ref) {
  vocabulary.received(support.read(running, id).recommendation.reads)
}

pub fn a_record_from_before_reads_beside_a_new_one_test() {
  use running <- support.with_app("generations", fn(s) { s })
  // Each dispute owes 80.00, of which 20.00 is the chargeback fee.
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-8001",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let before = admitted_before(running, world.request("r-g1", "O-8001"))
  let since = support.ask(running, "r-g2", "O-8002", "partial", 8000)

  // The two name their reads differently.
  assert list.map(read_refs(running, before), fn(ref) { ref.id })
    == ["O-8001", "O-8001", "dora"]
  assert list.map(read_refs(running, since), fn(ref) { ref.id })
    == [
      "{\"order\":\"O-8002\"}",
      "{\"order\":\"O-8002\"}",
      "{\"seller\":\"dora\"}",
    ]

  // Finance opens both cards over MCP. Each shows its three reads as they
  // were read; neither flags an input while the world stands, and each
  // flags its dispute once it is revised.
  let bia = support.desk(running, "bia")
  let shown = fn(id) {
    let assert Ok(mcp.Succeeded(card, _)) =
      mcp.call(bia, desk_tools.open_definition(), OpenRequest(id))
    #(
      list.map(card.pulled, fn(i) { i.ref.kind }),
      list.filter_map(card.pulled, fn(i) {
        case i.now {
          Some(_) -> Ok(i.ref.kind)
          None -> Error(Nil)
        }
      }),
      list.map(card.pulled, fn(i) { result.is_ok(i.content) }),
    )
  }
  let three = [domain.read_order, domain.read_dispute, domain.read_history]
  let resolved = [True, True, True]
  assert shown(before) == #(three, [], resolved)
  assert shown(since) == #(three, [], resolved)
  list.each(["O-8001", "O-8002"], fn(order) {
    let assert Ok(dispute) = db.dispute(running.db, order)
    let assert Ok(Nil) =
      db.put_dispute(
        running.db,
        domain.Dispute(..dispute, note: "reviewed again"),
      )
  })
  assert shown(before) == #(three, [domain.read_dispute], resolved)
  assert shown(since) == #(three, [domain.read_dispute], resolved)

  // Both are decided, exported from the record alone, and replayed: the
  // candidate reads the order, the dispute and the history each record
  // holds, by whichever argument it holds them.
  let assert Ok(decisions.VerdictStands(_)) =
    support.decide(running, before, "bia", Approve)
  let assert Ok(decisions.VerdictStands(_)) =
    support.decide(running, since, "bia", Approve)
  let assert Ok(records) =
    review.records(running.deps.pool, app.payout_desk(running))
  let known = review.begun(records)
  assert list.length(known) == 2
  let #(examples, missing) = review.export(running.db, known)
  assert missing == []
  assert list.map(examples, fn(example) {
      list.map(learning.reads(example), fn(read) { { read.0 }.id })
    })
    |> list.sort(fn(a, b) { list_compare(a, b) })
    == [
      ["O-8001", "O-8001", "dora"],
      [
        "{\"order\":\"O-8002\"}",
        "{\"order\":\"O-8002\"}",
        "{\"seller\":\"dora\"}",
      ],
    ]
  let #(scored, changes) = review.replay(examples, review.stricter())
  assert scored.unanswered == []
  assert list.length(changes) == 2
  list.each(changes, fn(change) {
    // 80.00 owed less the 20.00 fee, as each record's dispute said when
    // it was read.
    assert change.candidate_cents == Ok(6000)
    assert change.decided == Some(8000)
  })
}

fn list_compare(a: List(String), b: List(String)) -> order.Order {
  string.compare(string.concat(a), string.concat(b))
}
