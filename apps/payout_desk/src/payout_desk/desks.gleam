//// The two decision points bound to their gated tools, their published
//// policies and the PostgreSQL port.
////
//// - `payout`: the gated tool writes the payout instruction inside the
////   transaction that releases it. Its guard re-checks that the seller's
////   account is active, and the desk's release check (`checking`) refuses
////   a payout that is not for its request's seller and order, and an
////   amount the available balance does not cover, and records the balance
////   it compared on the release. Nothing here pays: the settlement's
////   follower starts the workflow that does (`jobs`).
//// - `risk`: consulted for a seller with a recent chargeback. A rule
////   recommends, its policy lets the answer through, and its gated tool
////   informs the payout that consulted it, in the same transaction.

import decisions.{type Desk, type Gated, type Key, type Ordinary, Gated}
import decisions/fact
import decisions/key
import decisions/store.{type Port}
import decisions/tries
import decisions/vocabulary.{
  type Manifest, type Ref, FromOccurrence, Manifest, ParentOccurrence,
  Recommendation, Ref, RuleFired, Rules, Subject, Trigger,
}
import decisions_postgres.{type Tx}
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/time/duration.{type Duration}
import payout_desk/db
import payout_desk/domain.{type Payout, type Risk}
import pog

/// What the desks are built over.
pub type Desks {
  Desks(
    port: Port(Tx),
    validity: Duration,
    /// A fault point for the tests: `True` makes the payout's guard lose
    /// its database connection once more. `fn() { False }` otherwise.
    guard_fault: fn() -> Bool,
  )
}

pub fn payout(desks: Desks) -> Desk(Payout, Ordinary, Tx) {
  decisions.desk(
    domain.payout_point(validity: desks.validity),
    drives: fn(_) { write_instruction(desks) },
    under: fn(tx) {
      db.current_policy(
        decisions_postgres.connection(tx),
        domain.payout_point_name,
      )
    },
    over: desks.port,
  )
  |> decisions.checking(with: checked)
  |> decisions.consulting(with: fn(tx, consultation) {
    // A point is consulted by name; this desk knows one.
    case consultation.point == domain.risk_point_name {
      True ->
        assess(desks, tx, consultation.occurrence, consultation.subject.id)
      False -> Error("no point answers " <> consultation.point)
    }
  })
}

pub fn risk(desks: Desks) -> Desk(Risk, Ordinary, Tx) {
  decisions.desk(
    domain.risk_point(),
    drives: fn(_) { inform_payout(desks) },
    under: fn(tx) {
      db.current_policy(
        decisions_postgres.connection(tx),
        domain.risk_point_name,
      )
    },
    over: desks.port,
  )
}

/// The release check: the payout that stands is for its request, and the
/// seller's available balance covers it.
fn checked(
  tx: Tx,
  release: decisions.ToRelease(Payout),
) -> Result(List(Ref), vocabulary.Stop) {
  use Nil <- result.try(for_its_request(tx, release))
  covered(tx, release)
}

/// The payout that stands names the seller and the order of the request in
/// its context. A payout the agent proposes is written that way
/// (`domain.payout_for`), so this refuses what was not: a payout filed
/// while the proposal still named its own seller and order, or a correction
/// written past the desk's tools. The instruction, the balance compared and
/// the provider's payment all use the payout's seller and order, while the
/// guard and the policy's signals are about the request's.
fn for_its_request(
  tx: Tx,
  release: decisions.ToRelease(Payout),
) -> Result(Nil, vocabulary.Stop) {
  case
    not_for_its_request(
      decisions_postgres.connection(tx),
      release.context,
      release.output,
    )
  {
    Ok(None) -> Ok(Nil)
    Ok(Some(reason)) -> Error(vocabulary.Refuse(reason))
    Error(error) -> Error(unsure(error))
  }
}

/// Why `payout` is not for the request `context` names, or `None` when it
/// is: what the release check refuses with, and what the desk's tools show
/// finance before anyone approves. A context that names no request, or one
/// that is not stored, is a reason too; a database that does not answer is
/// the `Error`.
pub fn not_for_its_request(
  conn: pog.Connection,
  context: Manifest,
  payout: Payout,
) -> Result(Option(String), db.DbError) {
  case context.refs {
    [Ref(kind: "request", id:, ..), ..] ->
      case db.request(conn, id) {
        Ok(#(request, _)) -> Ok(domain.not_for(payout, request))
        Error(db.NotFound(_) as missing) -> Ok(Some(db.describe(missing)))
        Error(error) -> Error(error)
      }
    _ -> Ok(Some("the payout's context names no request"))
  }
}

/// The seller's available balance covers the payout
/// that stands. The balance it compared is recorded on the release. A
/// balance that does not cover it refuses the release; a database that
/// does not answer says nothing about it (`Unsure`), so it is tried again.
fn covered(
  tx: Tx,
  release: decisions.ToRelease(Payout),
) -> Result(List(Ref), vocabulary.Stop) {
  let payout = release.output
  use #(_, available) <- result.try(
    db.available(decisions_postgres.connection(tx), payout.seller)
    |> result.map_error(unsure),
  )
  let asked = domain.cents_to_int(payout.amount_cents)
  case available >= asked {
    True ->
      Ok([
        Ref(
          kind: "seller_available_cents",
          id: payout.seller,
          revision: int.to_string(available),
        ),
      ])
    False ->
      Error(vocabulary.Refuse(db.describe(db.Insufficient(available, asked))))
  }
}

/// A database failure is no judgment about the release: try again.
fn unsure(error: db.DbError) -> vocabulary.Stop {
  vocabulary.Unsure(db.describe(error))
}

/// The payout's gated tool. Its guard re-checks that the seller's account
/// is active; the release check above compares the amount.
fn write_instruction(desks: Desks) -> Gated(Payout, Tx) {
  Gated(
    name: "write_payout_instruction",
    guard: fn(tx, subject) {
      use Nil <- result.try(case desks.guard_fault() {
        True -> Error(vocabulary.Unsure("the database connection dropped"))
        False -> Ok(Nil)
      })
      use #(status, _) <- result.try(
        db.available(decisions_postgres.connection(tx), subject.id)
        |> result.map_error(unsure),
      )
      case status {
        "active" ->
          Ok([Ref(kind: "seller_status", id: subject.id, revision: status)])
        _ -> Error(vocabulary.Refuse("the seller's account is " <> status))
      }
    },
    execute: fn(tx, released) {
      let payout: Payout = decisions.output(released)
      db.write_instruction(
        decisions_postgres.connection(tx),
        db.Instruction(
          release_key: decisions.release_key(released),
          occurrence: decisions.key_to_string(decisions.occurrence_of(released)),
          seller: payout.seller,
          order: payout.order,
          amount_cents: domain.cents_to_int(payout.amount_cents),
        ),
      )
      |> result.map_error(unsure)
    },
  )
}

/// The consult handler: the risk rule recommends about the seller, once
/// per consulting payout. The rule answers in the consulting transaction,
/// so its expectation is written with the recommendation and allows that
/// one try; a recommendation written with its expectation is never late,
/// so `recommend_by` bounds nothing here.
fn assess(
  desks: Desks,
  tx: Tx,
  payout: Key,
  seller: String,
) -> Result(Nil, String) {
  use chargebacks <- result.try(
    db.chargebacks_90_days(decisions_postgres.connection(tx), seller)
    |> result.map_error(db.describe),
  )
  let payout_id = decisions.key_to_string(payout)
  // A payout key is at most 71 bytes (`jobs.request_key`), so this one fits.
  use risk_key <- result.try(
    decisions.key("risk:" <> payout_id) |> result.map_error(key.describe),
  )
  decisions.recommend_once(
    risk(desks),
    tx,
    key: risk_key,
    expectation: decisions.expectation(
      trigger: Trigger(kind: "consultation", id: payout_id),
      about: Subject(kind: "seller", id: seller),
      // Bounds nothing: the recommendation is written with its expectation.
      recommend_by: decisions.Within(duration.minutes(1)),
      tries: tries.one,
    ),
    proposal: decisions.proposal(
      context: Manifest(
        refs: [Ref("chargebacks_90_days", seller, int.to_string(chargebacks))],
        renderer: "risk-1",
      ),
      recommending: Recommendation(
        output: domain.assess_risk(chargebacks),
        by: Rules(name: "chargeback-rule", version: "1"),
        explanation: RuleFired("chargebacks_in_90_days"),
        signals: [],
        reads: vocabulary.no_reads,
      ),
    )
      |> decisions.hanging_from(FromOccurrence(payout)),
  )
  |> result.replace(Nil)
  |> result.map_error(decisions.describe)
}

/// The risk point's gated tool: its released answer becomes a fact of the
/// payout that consulted it.
fn inform_payout(desks: Desks) -> Gated(Risk, Tx) {
  Gated(
    name: "inform_payout",
    guard: fn(_, _) { Ok([]) },
    execute: fn(tx, released) {
      use consulted_by <- result.try(case decisions.parent(released) {
        Some(ParentOccurrence(id:)) -> Ok(id)
        _ -> Error(vocabulary.Refuse("the risk answer hangs from no payout"))
      })
      let answer: Risk = decisions.output(released)
      decisions.inform(
        payout(desks),
        tx,
        occurrence: consulted_by,
        from: domain.risk_point_name,
        facts: [fact.set(domain.risk_level(), answer.level)],
      )
      |> result.replace(Nil)
      |> result.map_error(fn(refusal) {
        case decisions.disposition(refusal) {
          decisions.Redeliver | decisions.Backoff ->
            vocabulary.Unsure(decisions.describe(refusal))
          decisions.SetAside | decisions.Drop ->
            vocabulary.Refuse(decisions.describe(refusal))
        }
      })
    },
  )
}
