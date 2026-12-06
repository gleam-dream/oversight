//// Records of two generations side by side. A payout admitted before the
//// reads were derived from the run named each read by a bare id (the order
//// or the seller) and kept its evidence under that reference; one admitted
//// since names it by its question as canonical JSON. Both keep reading,
//// exporting and replaying, and a card flags an input of either that
//// changed.

import decisions
import decisions/fact
import decisions/learning
import decisions/model
import decisions/vocabulary.{
  type Ref, Approve, Manifest, ParentRun, Recommendation, RunAction, Subject,
  Trigger,
}
import decisions_postgres
import fabric/run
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
import payout_desk/jobs
import payout_desk/reads
import payout_desk/review
import payout_desk/world
import relay/client as mcp
import support

/// Admit a payout for `request` as the application did before the reads
/// were derived from the run: each read captured as evidence under its
/// tool's name and the bare id it was asked about, the recommendation
/// reporting those references, and the handed-over call as its trigger and
/// explanation. No agent runs.
fn admitted_before(running: App, request: domain.Request) -> String {
  let conn = running.db
  let assert Ok(Nil) = db.put_request(conn, request, world.fiona)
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
      trigger: Trigger("tool_call", run.action_ref_to_string(action)),
      about: Subject("seller", request.seller),
      context: Manifest(refs: [ref], renderer: "payout-1"),
      recommending: Recommendation(
        output: domain.Payout(
          seller: request.seller,
          order: request.order,
          amount_cents: 8000,
          reason: "dispute correction",
        ),
        by: payout_agent.recommender_id,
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
    |> decisions.hanging_from(ParentRun(run.id_to_string(action.run)))
  let key = jobs.request_key(request.id)
  let assert Ok(known) =
    decisions_postgres.transaction_with(running.deps.pool, fn(tx) {
      use Nil <- result.try(
        decisions.expect(
          app.payout_desk(running),
          tx,
          key:,
          trigger: Trigger("request", request.id),
          about: Subject("seller", request.seller),
        )
        |> decisions_postgres.desk,
      )
      use known <- result.try(
        decisions.recommend_once(app.payout_desk(running), tx, key:, proposal:)
        |> decisions_postgres.desk,
      )
      db.admitted(decisions_postgres.connection(tx), request.id, known.id)
      |> result.replace(known)
      |> result.map_error(decisions_postgres.Own)
    })
  known.id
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
  let assert Ok(_) = support.decide(running, before, "bia", Approve)
  let assert Ok(_) = support.decide(running, since, "bia", Approve)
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
