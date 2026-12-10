//// Learning from the recorded payouts: export each one as a self-contained
//// example, tally how often finance let the agent's proposal through and
//// how often it lowered the amount, and replay a stricter candidate model
//// against what finance decided.
////
//// A replay runs the candidate on the example alone: the request and the
//// reads the agent's model received, as they were recorded. It reaches no
//// database, no provider and no gated tool.

import decisions
import decisions/ending
import decisions/key
import decisions/learning.{type Example, type Replay, type Tally, Archive}
import decisions/model.{type Model}
import decisions/occurrence.{type Occurrence}
import decisions/vocabulary.{Correct, Recommendation, RuleFired, Rules}
import decisions_postgres
import gleam/list
import gleam/option.{type Option}
import gleam/result
import gleam/string
import gleam/time/timestamp
import payout_desk/domain.{type Payout, Payout}
import payout_desk/jobs
import payout_desk/reads
import pog

/// What finance did with the agent's proposals, and how requests fared
/// before there was one.
pub type Summary {
  Summary(
    /// Agreement as `decisions/learning` counts it: of the payouts people
    /// let through, how many went through as the agent proposed.
    tally: Tally,
    /// Payouts where finance lowered the amount. The tally counts the
    /// rejections (`tally.rejected`).
    lowered: Int,
    /// Every request expected a payout; of those, how many the agent
    /// proposed in time, how many a newer event superseded before it did,
    /// how many lapsed at their deadline or were given up after their last
    /// try, and how many still wait for one.
    coverage: learning.Coverage,
    /// The requests with no payout, oldest first: still worked, failing,
    /// or ended before the agent proposed.
    without_payout: List(Unpaid),
  )
}

/// A request whose record holds no payout.
pub type Unpaid {
  Unpaid(
    request: String,
    /// How many of its agent's runs failed so far.
    attempts: Int,
    /// Why the last of them failed (`decisions/model.describe`).
    last: Option(String),
    /// What ended the record before the agent proposed: its deadline, a
    /// newer event, or its last try's failure. `None` while a payout is
    /// still expected, so a run is in flight or the next is due.
    ended: Option(ending.ExpiryCause),
  )
}

/// Every payout record, whether or not its agent proposed.
pub fn records(
  db: decisions_postgres.Pool,
  desk: decisions.Desk(Payout, decisions.Ordinary, decisions_postgres.Tx),
) -> Result(List(decisions.Record(Payout)), String) {
  decisions_postgres.transaction(db, fn(tx) {
    use ids <- result.try(
      decisions_postgres.inspection().occurrences(tx, domain.payout_point_name)
      |> result.map_error(decisions.StoreFailed),
    )
    list.sort(ids, string.compare)
    |> list.try_map(fn(id) {
      use key <- result.try(
        decisions.key(id)
        |> result.map_error(fn(error) {
          decisions.Unreadable(id <> " is no key: " <> key.describe(error))
        }),
      )
      decisions.read_record(desk, tx, key:)
    })
  })
  |> result.map_error(decisions_postgres.describe)
}

/// The payouts the agent proposed, among `records`.
pub fn begun(
  records: List(decisions.Record(Payout)),
) -> List(Occurrence(Payout)) {
  list.filter_map(records, fn(record) {
    case record {
      decisions.Begun(known) -> Ok(known)
      decisions.NotBegun(_) -> Error(Nil)
    }
  })
}

pub fn summary(records: List(decisions.Record(Payout))) -> Summary {
  let known = begun(records)
  Summary(
    tally: learning.tally(known) |> learning.total,
    lowered: list.count(known, lowered),
    coverage: learning.coverage(records),
    without_payout: list.filter_map(records, unpaid),
  )
}

fn unpaid(record: decisions.Record(Payout)) -> Result(Unpaid, Nil) {
  case record {
    decisions.Begun(_) -> Error(Nil)
    decisions.NotBegun(pending) ->
      Ok(Unpaid(
        request: jobs.request_of_key(pending.id)
          |> result.unwrap(decisions.key_to_string(pending.id)),
        attempts: list.length(pending.attempts),
        last: list.last(pending.attempts)
          |> result.map(fn(attempt) { model.describe(attempt.failure.cause) })
          |> option.from_result,
        ended: pending.ended,
      ))
  }
}

fn lowered(known: Occurrence(Payout)) -> Bool {
  list.any(occurrence.verdicts(known), fn(given) {
    case given.verdict {
      Correct(output:, ..) ->
        domain.cents_to_int(output.amount_cents)
        < domain.cents_to_int(known.recommendation.output.amount_cents)
      _ -> False
    }
  })
}

/// Each payout as it was known now, with every input resolved from the
/// record. One the archive cannot resolve is left out and named.
pub fn export(
  db: pog.Connection,
  known: List(Occurrence(Payout)),
) -> #(List(Example(Payout)), List(#(String, learning.ExportError))) {
  let archive =
    Archive(
      render: fn(context) { Ok(context.renderer) },
      reads: fn(_) { [] },
      content: reads.content(db),
    )
  let now = timestamp.system_time()
  list.fold(known, #([], []), fn(done, k) {
    case learning.example(k, as_of: now, from: archive) {
      Ok(example) -> #([example, ..done.0], done.1)
      Error(error) -> #(done.0, [
        #(decisions.key_to_string(k.id), error),
        ..done.1
      ])
    }
  })
  |> fn(done) { #(list.reverse(done.0), list.reverse(done.1)) }
}

/// A stricter payout rule: the seller bears the chargeback fee, so it
/// proposes what the dispute owes less the fee. When nothing is left to
/// pay it proposes nothing, and says why.
pub fn stricter() -> Model(Payout) {
  model.over(domain.read_case(), fn(case_: domain.Case) {
    use amount_cents <- result.map(
      domain.cents(case_.dispute.seller_owed_cents - case_.dispute.fee_cents)
      |> result.map_error(fn(why) { model.failure(model.Declined(why)) }),
    )
    Recommendation(
      output: Payout(
        seller: case_.request.seller,
        order: case_.request.order,
        amount_cents:,
        reason: "dispute correction, less the chargeback fee",
      ),
      by: Rules(name: "seller_bears_fee", version: "1"),
      explanation: RuleFired("owed_less_fee"),
      signals: [],
      reads: vocabulary.no_reads,
    )
  })
}

/// What a candidate would have proposed for one payout, beside what was
/// recorded.
pub type Change {
  Change(
    occurrence: String,
    proposed_cents: Int,
    decided: Option(Int),
    candidate_cents: Result(Int, model.Failure),
  )
}

/// Replay `candidate` on the examples: its score against what finance let
/// through, and what it would have proposed for each payout.
pub fn replay(
  examples: List(Example(Payout)),
  candidate: Model(Payout),
) -> #(Replay, List(Change)) {
  let scored =
    learning.replay(examples, candidate, same: fn(a: Payout, b: Payout) {
      a.amount_cents == b.amount_cents
    })
  let changes =
    list.map(examples, fn(example) {
      let known = learning.known(example)
      Change(
        occurrence: decisions.key_to_string(known.id),
        proposed_cents: domain.cents_to_int(
          known.recommendation.output.amount_cents,
        ),
        decided: occurrence.final(known)
          |> option.map(fn(p: Payout) { domain.cents_to_int(p.amount_cents) }),
        candidate_cents: model.run(
          candidate,
          known.context,
          learning.sources(example),
        )
          |> result.map(fn(r) { domain.cents_to_int(r.output.amount_cents) }),
      )
    })
  #(scored, changes)
}
