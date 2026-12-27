//// The policy as data at work: a small payout the seller's dispute won
//// proceeds by itself; a seller with recent chargebacks is assessed by the
//// consulted `risk` point first; a rejection, an expiry and a release the
//// release check refuses each reach the seller as what really happened.

import decisions
import decisions/fact
import decisions/occurrence
import decisions/page
import decisions/policy
import decisions/store
import decisions/vocabulary.{
  Agent, Approve, Manifest, Reason, Recommendation, Reject, RuleFired, Rules,
  Subject, Trigger,
}
import decisions_postgres
import decisions_postgres/queue
import gleam/list
import gleam/option.{Some}
import gleam/result
import gleam/string
import gleam/time/duration
import gleam/time/timestamp
import payout_desk/app
import payout_desk/db
import payout_desk/desks
import payout_desk/domain.{Payout}
import support

pub fn a_small_payout_the_seller_won_proceeds_by_policy_test() {
  use running <- support.with_app("small", fn(s) { s })
  let id = support.ask(running, "r-small", "O-3001", domain.won_by_seller, 4000)
  let known = support.read(running, id)
  assert fact.get(known.recommendation.signals, domain.dispute_for_seller())
    == Ok(True)
  // Accepted by the policy and held, so finance may still take it back
  // (`robustness_test` withdraws one).
  let assert occurrence.Held(by: occurrence.ByPolicy(version), ..) =
    known.status
  assert version == domain.payout_policy_version
  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "paid"
  assert told.message == "Dora, we paid you 40.00 (receipt rcpt-1001)."
}

pub fn a_seller_with_chargebacks_is_assessed_by_risk_first_test() {
  use running <- support.with_app("risk", fn(s) { s })
  let assert Ok(Nil) = db.add_chargeback(running.db, "dora", 10)
  let assert Ok(Nil) = db.add_chargeback(running.db, "dora", 40)
  let id = support.ask(running, "r-risk", "O-3002", "partial", 8000)
  let known = support.read(running, id)
  // The risk point's settlement informed the payout, and the policy, read
  // again, asks for two approvals.
  assert known.informed == [fact.set(domain.risk_level(), "high")]
  let assert occurrence.Awaiting(eligible:) = known.status
  assert policy.approvals(eligible) == 2
  let assert Ok(about) =
    queue.about(
      running.deps.pool,
      vocabulary.Subject("seller", "dora"),
      limit: page.size(10),
    )
  assert list.map(about, fn(s) { s.point }) |> list.sort(string.compare)
    == ["payout", "risk"]
}

/// Another transaction holds the risk assessment's key past the lock
/// timeout, so the consulted desk refuses for a busy store. The payout's own
/// call answers that it may be sent again and records nothing, and the next
/// one is assessed.
pub fn a_busy_risk_desk_is_not_a_failed_consult_test() {
  use running <- support.with_app("risk_busy", fn(s) { s })
  let assert Ok(Nil) = db.add_chargeback(running.db, "dora", 10)
  let assert Ok(Nil) = db.add_chargeback(running.db, "dora", 40)
  let assert Ok(short) = store.lock_timeout(milliseconds: 200)
  let desks =
    desks.Desks(
      ..running.desks,
      port: decisions_postgres.port(decisions_postgres.with_lock_timeout(
        running.store,
        Some(short),
      )),
    )
  let key = support.payout_key("r-busy")
  let recommend = fn() {
    decisions_postgres.transaction(running.deps.pool, fn(tx) {
      decisions.recommend_once(
        desks.payout(desks),
        tx,
        key:,
        trigger: Trigger("request", "r-busy"),
        about: Subject("seller", "dora"),
        proposal: decisions.proposal(
          context: Manifest(refs: [], renderer: "payout-1"),
          recommending: Recommendation(
            output: Payout("dora", "O-3002", support.cents(8000), "partial"),
            by: Rules(name: "test", version: "1"),
            explanation: RuleFired("test"),
            signals: [fact.set(domain.recent_chargeback(), True)],
            reads: vocabulary.no_reads,
          ),
        ),
      )
      |> result.try(decisions.once_occurrence)
    })
  }
  let risk = support.key("risk:" <> decisions.key_to_string(key))
  let held =
    decisions_postgres.transaction(running.deps.pool, fn(tx) {
      // Looking at the key locks it for this transaction.
      assert decisions.attempt(desks.risk(desks), tx, key: risk)
        == Error(decisions.NotExpected)
      Ok(support.first(support.race(1, fn(_) { recommend() })))
    })
  let assert Ok(Error(decisions.StoreFailed(store.Contended(_)) as busy)) = held
  assert decisions.disposition(busy) == decisions.Redeliver
  let assert Ok(known) = recommend()
  assert known.informed == [fact.set(domain.risk_level(), "high")]
}

pub fn a_rejection_is_told_with_its_reason_test() {
  use running <- support.with_app("reject", fn(s) { s })
  let id = support.ask(running, "r-reject", "O-3003", "partial", 8000)
  let assert Ok(decisions.VerdictStands(known)) =
    support.decide(
      running,
      id,
      "bia",
      Reject(Reason("buyer_won", Some("the buyer won the dispute in full"))),
    )
  let assert occurrence.Rejected(by: occurrence.ByValidator("bia"), ..) =
    known.status
  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "rejected"
  assert told.from_agent
  assert told.message
    == "Dora, finance did not approve the payout: the buyer won the dispute in full."
  assert db.instructions_of(running.db, id) == Ok(0)
}

pub fn an_expired_request_is_told_that_nothing_was_paid_test() {
  use running <- support.with_app("expire", fn(s) {
    app.Settings(..s, validity: duration.seconds(2))
  })
  let id = support.ask(running, "r-expire", "O-3004", "partial", 8000)
  let assert Some(told) = support.told(running, id, 20_000)
  let assert occurrence.Expired(_) = support.read(running, id).status
  assert told.outcome == "expired"
  // A verdict after the validity is refused.
  let assert Error(decisions.NotAwaiting) =
    support.decide(running, id, "bia", Approve)
}

pub fn a_release_the_balance_does_not_cover_is_refused_and_kept_test() {
  // A person's approval releases at once: the release check runs in the
  // verdict's transaction.
  use running <- support.with_app("refused", fn(s) { s })
  let id = support.ask(running, "r-refused", "O-3005", "partial", 8000)
  // The balance drops below the payout after the agent proposed it.
  let assert Ok(Nil) = db.put_seller(running.db, "dora", 5000)
  let assert Ok(decisions.VerdictRefused(
    refusal: decisions.ToolRefused(reason:),
    ..,
  )) = support.decide(running, id, "bia", Approve)
  assert reason == "the balance has 50.00 available, the payout asks 80.00"
  // The verdict's transaction rolled back; a second one kept the refusal.
  let known = support.read(running, id)
  let assert occurrence.Awaiting(_) = known.status
  assert list.length(occurrence.refusals(known)) == 1
  assert db.instructions_of(running.db, id) == Ok(0)
}

pub fn a_release_refused_after_the_hold_is_told_as_refused_test() {
  use running <- support.with_app("refused_hold", fn(s) {
    app.Settings(..s, hold: duration.seconds(2))
  })
  let id =
    support.ask(running, "r-refused2", "O-3006", domain.won_by_seller, 4000)
  let assert occurrence.Held(..) = support.read(running, id).status
  // The balance drops during the hold; the release checks it again.
  let assert Ok(Nil) = db.put_seller(running.db, "dora", 1000)
  let assert Some(told) = support.told(running, id, 20_000)
  let assert occurrence.Refused(_) = support.read(running, id).status
  assert told.outcome == "refused"
  assert db.instructions_of(running.db, id) == Ok(0)
}

pub fn a_new_policy_version_changes_the_undo_window_only_for_new_payouts_test() {
  use running <- support.with_app("window", fn(s) {
    app.Settings(..s, hold: duration.seconds(2))
  })
  let window = fn(id) {
    let known = support.read(running, id)
    let assert occurrence.Held(until:, ..) = known.status
    timestamp.difference(occurrence.recommended_at(known), until)
    |> duration.to_milliseconds
  }
  // The published version holds a small payout for 2 seconds.
  let first = support.ask(running, "r-v1", "O-3007", domain.won_by_seller, 4000)
  assert window(first) == 2000
  // The next version says 10 seconds. It is publishable, and it applies to the
  // payouts that arrive after it.
  let v2 =
    domain.payout_policy(
      version: domain.payout_policy_version + 1,
      hold: duration.seconds(10),
    )
  let point = domain.payout_point(validity: duration.hours(48))
  assert decisions.publishable(point, v2) == Ok(Nil)
  let assert Ok(Nil) = db.publish(running.db, point, v2)
  let second =
    support.ask(running, "r-v2", "O-3008", domain.won_by_seller, 3000)
  assert window(second) == 10_000
  // The payout already held keeps the window its version gave it.
  assert window(first) == 2000
  let assert Some(told) = support.told(running, first, 20_000)
  assert told.outcome == "paid"
  let assert occurrence.Held(..) = support.read(running, second).status
}

/// What the published policy says now about a payout of 20.00 whose
/// dispute the seller won, with `more` as the other signals.
fn small_won_dispute(more: List(#(String, vocabulary.Fact))) -> policy.Outcome {
  let facts = [
    fact.set(domain.amount(), 20.0),
    fact.set(domain.dispute_for_seller(), True),
    ..more
  ]
  let #(now, _) =
    policy.timeline(
      domain.payout_policy(
        version: domain.payout_policy_version,
        hold: duration.minutes(10),
      ),
      Agent(kind: "payout-agent", version: "1"),
      facts,
      waited: 0,
    )
  now
}

/// A small payout whose dispute the seller won, asking no more than the
/// dispute owes, proceeds when the seller has no recent chargeback: no
/// consult was needed, so the absent risk answer stops nothing.
pub fn a_small_won_dispute_without_chargebacks_proceeds_test() {
  assert small_won_dispute([
      fact.set(domain.recent_chargeback(), False),
      fact.set(domain.exceeds_owed(), False),
    ])
    == policy.Proceed(sample: policy.Never, hold: Some(duration.minutes(10)))
}

/// A small payout that asks more than the dispute owes does not proceed by
/// itself, and neither does one for which nothing says whether it does:
/// finance is asked.
pub fn a_small_payout_above_what_is_owed_asks_finance_test() {
  let asks = policy.Ask(policy.SomeoneElseHolding(domain.finance))
  assert small_won_dispute([
      fact.set(domain.recent_chargeback(), False),
      fact.set(domain.exceeds_owed(), True),
    ])
    == asks
  assert small_won_dispute([fact.set(domain.recent_chargeback(), False)])
    == asks
}

/// Without the seller's history the policy cannot tell whether risk must be
/// consulted, so finance is asked instead of the payout proceeding.
pub fn a_payout_without_the_sellers_history_asks_finance_test() {
  assert small_won_dispute([fact.set(domain.exceeds_owed(), False)])
    == policy.Ask(policy.SomeoneElseHolding(domain.finance))
}
