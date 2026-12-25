//// One live request per order. A won dispute owes its seller once, and
//// the policy compares each payout alone with what the dispute owes, so
//// intake takes a request for an order only when no other request for it
//// is open or paid. A request that ends unpaid frees its order.

import decisions
import decisions/vocabulary.{Reason, Reject}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import payout_desk/app
import payout_desk/db
import payout_desk/domain
import payout_desk/jobs
import payout_desk/provider
import payout_desk/world
import pog
import support

/// Dora's dispute was won and owes her 40.00. Her first request is paid
/// 40.00 by policy; a second request for the same order is refused, so the
/// dispute is not paid twice.
pub fn a_paid_order_is_not_requested_again_test() {
  use running <- support.with_app("paid_twice", fn(s) { s })
  let id = support.ask(running, "r-o1", "O-9901", domain.won_by_seller, 4000)
  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "paid"
  assert db.balance(running.db, world.dora) == Ok(#(200_000 - 4000, 0))
  assert app.request(
      running,
      world.request("r-o2", "O-9901"),
      requested_by: world.fiona,
    )
    == Error(jobs.OrderAlreadyRequested(order: "O-9901"))
  let assert Error(refusal) =
    app.request(
      running,
      world.request("r-o2", "O-9901"),
      requested_by: world.fiona,
    )
  assert jobs.describe_not_requested(refusal)
    == "order O-9901 already has a payout request open or paid"
  assert result_is_missing(db.request(running.db, "r-o2"))
  assert db.balance(running.db, world.dora) == Ok(#(200_000 - 4000, 0))
}

fn result_is_missing(found: Result(a, db.DbError)) -> Bool {
  case found {
    Error(db.NotFound(_)) -> True
    _ -> False
  }
}

/// Eight requests for one order arrive at once: exactly one is taken, and
/// each other is refused as the order already requested.
pub fn concurrent_requests_for_one_order_take_one_test() {
  use running <- support.with_app("racing_requests", fn(s) {
    app.Settings(..s, consumers: False)
  })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9902",
      status: domain.won_by_seller,
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let answers =
    support.race(8, fn(n) {
      app.request(
        running,
        world.request("r-race-" <> int.to_string(n), "O-9902"),
        requested_by: world.fiona,
      )
    })
  assert support.count(answers, fn(a) { a == Ok(Nil) }) == 1
  assert support.count(answers, fn(a) {
      a == Error(jobs.OrderAlreadyRequested(order: "O-9902"))
    })
    == 7
  assert list.length(answers) == 8
}

/// Finance rejects Dora's request. The rejected request frees the order,
/// and her next request for it is taken.
pub fn a_rejected_request_frees_its_order_test() {
  use running <- support.with_app("rerequest", fn(s) { s })
  let id = support.ask(running, "r-o3", "O-9903", "partial", 8000)
  assert app.request(
      running,
      world.request("r-o4", "O-9903"),
      requested_by: world.fiona,
    )
    == Error(jobs.OrderAlreadyRequested(order: "O-9903"))
  let assert Ok(decisions.VerdictStands(_)) =
    support.decide(running, id, "bia", Reject(Reason("buyer_won", None)))
  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "rejected"
  assert app.request(
      running,
      world.request("r-o5", "O-9903"),
      requested_by: world.fiona,
    )
    == Ok(Nil)
}

fn exec(db: pog.Connection, sql: String) -> Nil {
  let assert Ok(_) = pog.query(sql) |> pog.execute(db)
  Nil
}

/// A table of requests made before a request held its order is migrated
/// at start-up: a request whose seller was told it ended unpaid gives its
/// order up, and one still open holds it.
pub fn an_earlier_requests_table_holds_its_open_orders_test() {
  let settings = support.settings("earlier_requests")
  let first = support.start(settings)
  let assert Ok(Nil) =
    world.disputed(
      first.db,
      order: "O-9904",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  // The table as it was, and two requests for one order in it: the first
  // was rejected and its seller told so; the second is still open.
  exec(first.db, "ALTER TABLE requests DROP COLUMN holds_order")
  exec(
    first.db,
    "INSERT INTO requests (id, seller, order_id, text, requested_by, occurrence)
     VALUES ('r-old1', 'dora', 'O-9904', 'pay me', 'fiona', 'occurrence-old1'),
            ('r-old2', 'dora', 'O-9904', 'pay me', 'fiona', NULL)",
  )
  exec(
    first.db,
    "INSERT INTO replies (occurrence, seller, outcome, message, from_agent, agent_message)
     VALUES ('occurrence-old1', 'dora', 'rejected', 'rejected', false, '')",
  )
  app.stop(first)
  let assert Ok(second) = app.start(settings)
  assert app.request(
      second,
      world.request("r-o6", "O-9904"),
      requested_by: world.fiona,
    )
    == Error(jobs.OrderAlreadyRequested(order: "O-9904"))
  app.stop(second)
  provider.stop(settings.provider)
}
