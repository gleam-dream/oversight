//// The durable work around a payout, as Grind jobs, and the follower of the
//// payout point's settlements.
////
//// Who owns what:
////
//// - **Grind** owns delivery: each job, its lease, its retries. A job whose
////   handler died is replayed after its lease expires
////   (`ReplayAfterLeaseExpiry`), because every handler here converges on
////   what is already recorded.
//// - **Fabric** owns the agent's conversations (`fabric_postgres`). The run
////   that proposes ends when its policy hands the proposal over; it stays
////   there, with no process, as the occurrence's explanation. The follow-on
////   run that tells the outcome is a fresh run, found again by its request
////   when a telling is delivered twice.
//// - **decisions** owns the decision record, its wake-ups and settlement
////   notices (`decisions_postgres`), and the record of the effect
////   (`report`).
//// - **Saga** owns the payout's dependent steps and their compensation
////   (`workflow`).
//// - **The application** owns the joins: the request names its
////   occurrence; the occurrence's explanation names the run and the action;
////   the release key names the instruction, the Saga execution and the
////   provider's payment.
////
//// The jobs:
////
//// | Worker | Input | Does |
//// | --- | --- | --- |
//// | `payout.agent` | request id | Drives the agent's run until it hands `propose_payout` over, and admits the call at the `payout` point |
//// | `payout.pay` | occurrence id | Runs the payout workflow for a released occurrence and reports the effect |
//// | `payout.reconcile` | occurrence id | Settles an uncertain payout by asking the provider |
//// | `payout.tell` | occurrence id | Runs the follow-on run with what really happened, and tells the seller what the record says |

import decisions.{type Desk, type Key, type Ordinary}
import decisions/ending
import decisions/key
import decisions/model as decisions_model
import decisions/occurrence.{type Occurrence}
import decisions/tries
import decisions/vocabulary.{
  type Effect, FromRun, Manifest, NotPerformed, Performed, Subject, Trigger,
  Uncertain,
}
import decisions_fabric
import decisions_postgres
import fabric/agent.{type Agent}
import fabric/run
import fabric/store.{type Store}
import gleam/bit_array
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import gleam/time/timestamp
import grind
import grind/abandoned
import grind/job
import grind/worker.{type Worker}
import payout_desk/agent.{type Session, Session} as payout_agent
import payout_desk/db
import payout_desk/desks.{type Desks}
import payout_desk/domain.{type Payout, type Reply}
import payout_desk/events
import payout_desk/provider.{type Provider}
import payout_desk/workflow
import pog
import saga
import saga/durable
import saga/execution
import saga/storage.{type Storage}
import sinal/correlation

pub const queue = "payouts"

/// Everything a handler needs, captured when the workers are defined.
pub type Deps {
  Deps(
    jobs: grind.Grind,
    /// The pool the decision record's transactions start on.
    pool: decisions_postgres.Pool,
    runs: Store,
    agent: Agent(Session, Reply),
    desks: Desks,
    provider: Provider,
    sagas: Storage,
    provider_timeout_ms: Int,
    /// A fault point after the provider answered a payment, given the pay
    /// job's handler process; `fn(_) { Nil }` otherwise.
    after_paid: fn(process.Pid) -> Nil,
    /// A fault point after the agent's run handed its proposal over and
    /// ended, and before the proposal is admitted; `fn() { Nil }`
    /// otherwise.
    before_admit: fn() -> Nil,
    /// A fault point after a delivery found its try's run will hand
    /// nothing over (`attempt` and `drive`), and before it settles the try
    /// as failed; `fn() { Nil }` otherwise.
    before_failure: fn() -> Nil,
    /// How long a request's payout is expected (`request`).
    expected_for: duration.Duration,
    /// How many of a request's agent runs may fail before its payout is
    /// given up (`request`).
    tries: decisions.Tries,
  )
}

fn payouts(deps: Deps) -> Desk(Payout, Ordinary, decisions_postgres.Tx) {
  desks.payout(deps.desks)
}

// -- Workers ------------------------------------------------------------------------

type Handler =
  fn(Deps, pog.Connection, String) -> worker.Response(String, String)

fn define(
  deps: Deps,
  id: String,
  handler: Handler,
) -> Worker(String, String, String) {
  defined(id, fn(job, input) { handler(deps, worker.connection(job), input) })
}

fn defined(
  id: String,
  handle: fn(worker.Context, String) -> worker.Response(String, String),
) -> Worker(String, String, String) {
  let text = worker.codec(worker.infallible(json.string), decode.string)
  worker.responding(id, input: text, output: text, handle:)
  |> worker.with_error_codec(text)
  |> worker.with_queue(queue)
  |> worker.with_max_attempts(20)
  |> worker.with_retry_policy(fn(_, _) {
    worker.RetryAfter(duration.milliseconds(200))
  })
  // Every handler converges on what is recorded, so a lost one is replayed.
  |> worker.with_abandonment(worker.ReplayAfterLeaseExpiry(max_replays: 5))
}

/// The `payout.agent` job. Its key ends with it: a delivery that ends the
/// job for good abandons the request's key (`decisions.abandon`), with the
/// reason, so the expectation ends now and the settlement follower tells
/// the seller, instead of the key waiting for its deadline. A job ends for
/// good on its last counted attempt, when a delivery discards it (a refusal
/// no delivery changes, or a request that is not there), and when its
/// lease expiries use its replays up: Grind settles it, and the abandon
/// commits in Grind's own transaction.
///
/// Only a failed try with tries left delivers the job again uncounted (a
/// snooze), and the last try's failure ends the key instead, so the job
/// snoozes fewer times than the request has tries, which are at most
/// `max_tries`: its snooze limit, `max_tries`, never ends a request, even
/// one admitted with more tries than the application is configured with
/// now. Everything else that keeps a delivery from an outcome (a store or
/// Fabric that fails, a run still working at the drive's deadline) is a
/// counted attempt, retried after `backoff`. A job gets its request's
/// tries plus `outage_attempts` counted attempts, fixed when it is
/// admitted: a slow run may spend one attempt in each try, and trouble
/// still has twenty, about a quarter of an hour.
pub fn agent_worker(deps: Deps) -> Worker(String, String, String) {
  defined("payout.agent", fn(job, request_id) {
    propose(deps, worker.connection(job), request_id)
    |> ending_the_key(deps, job, request_id, _)
  })
  |> worker.with_max_snoozes(max_tries)
  |> worker.with_max_attempts(tries.count(deps.tries) + outage_attempts)
  |> worker.with_retry_policy(fn(_, attempt) {
    worker.RetryAfter(backoff(attempt))
  })
  |> decisions_postgres.with_settlement(fn(tx, job) {
    let reason =
      "abandoned after "
      <> int.to_string(abandoned.replays(job))
      <> " replays: each delivery died with its node or outlived its lease"
    case abandon(deps, tx, abandoned.input(job), reason) {
      Error(decisions.StoreFailed(_) as refusal) ->
        Error(decisions.describe(refusal))
      _ -> Ok(worker.ConfirmFailure(reason))
    }
  })
}

/// The most tries a request may have (`app.Settings.tries`): the agent
/// job's snooze limit.
pub const max_tries = 100

/// The agent job's counted attempts beyond one per try: what a store or
/// Fabric that fails may spend.
pub const outage_attempts = 20

/// How long the agent job waits after its `n`th failed try or counted
/// attempt: one second, doubled after each, at most 64.
fn backoff(n: Int) -> duration.Duration {
  duration.seconds(power_of_two(int.clamp(n - 1, min: 0, max: 6)))
}

fn power_of_two(n: Int) -> Int {
  case n {
    0 -> 1
    _ -> 2 * power_of_two(n - 1)
  }
}

/// The agent job's answer, with the request's key abandoned first when the
/// answer ends the job for good.
fn ending_the_key(
  deps: Deps,
  job: worker.Context,
  request_id: String,
  response: worker.Response(String, String),
) -> worker.Response(String, String) {
  case response {
    worker.Failed(reason) ->
      case worker.attempt(job) >= worker.max_attempts(job) {
        True -> worker.Failed(ended(deps, request_id, reason))
        False -> response
      }
    worker.Discarded(reason) ->
      worker.Discarded(ended(deps, request_id, reason))
    worker.Cancelled(reason) ->
      worker.Cancelled(ended(deps, request_id, reason))
    worker.Succeeded(_) | worker.Snoozed(..) | worker.Uncertain(_) -> response
  }
}

/// Abandon the request's key in a transaction of its own, and give the
/// job's reason. Grind offers no transaction of its own for a job that
/// fails or is discarded, so an abandon the desk refuses cannot roll the
/// job's end back: it is added to the reason and announced
/// (`events.NotAbandoned`), and a key still open lapses at its deadline.
fn ended(deps: Deps, request_id: String, reason: String) -> String {
  case
    decisions_postgres.refusing(deps.pool, abandon(deps, _, request_id, reason))
  {
    // A key never expected has nothing to end.
    Ok(Nil) | Error(decisions.NotExpected) -> reason
    Error(refusal) -> {
      let reason =
        reason <> "; the key was not abandoned: " <> decisions.describe(refusal)
      events.announce(request_id, events.NotAbandoned, reason)
      reason
    }
  }
}

/// Abandon the request's key, in `tx`, with why its agent job ended. A
/// request id that names no key has no record to abandon.
fn abandon(
  deps: Deps,
  tx: decisions_postgres.Tx,
  request_id: String,
  reason: String,
) -> Result(Nil, decisions.Refusal) {
  case request_key(request_id) {
    Error(_) -> Ok(Nil)
    Ok(key) ->
      decisions.abandon(
        payouts(deps),
        tx,
        key:,
        reason: "the agent job ended: " <> reason,
      )
      |> result.replace(Nil)
  }
}

pub fn pay_worker(deps: Deps) -> Worker(String, String, String) {
  define(deps, "payout.pay", pay)
}

pub fn reconcile_worker(deps: Deps) -> Worker(String, String, String) {
  define(deps, "payout.reconcile", reconcile)
}

pub fn tell_worker(deps: Deps) -> Worker(String, String, String) {
  define(deps, "payout.tell", tell)
}

/// Submit a job in the caller's transaction, once per `id`.
fn submit(
  deps: Deps,
  tx: pog.Connection,
  definition: Worker(String, String, String),
  input: String,
  request: String,
  after: Option(duration.Duration),
) -> Result(Nil, String) {
  let submitted =
    job.new(definition, input)
    |> job.with_id(worker.id(definition) <> ":" <> input)
    |> job.with_correlation(correlation.from_key(request))
  let submitted = case after {
    Some(delay) -> job.after(submitted, delay)
    None -> submitted
  }
  grind.submit_in(deps.jobs, tx, submitted)
  |> result.replace(Nil)
  |> result.map_error(grind.describe_submit_error)
}

/// The occurrence's key: the request's. A request is one payout: its
/// expectation, any failed attempt of its agent and the occurrence its
/// gated tool call becomes are one record, and a redelivered or replayed
/// tool call of the request's run admits nothing twice. The request is the
/// occurrence's trigger, as it is its expectation's; the call's own
/// identity (run and action) is its explanation, and its run its parent.
/// A request id is at most 64 bytes, so the key, and the release key that
/// adds `release:` to it, stay well within the store's 255; an id that
/// holds U+0000 is no key.
pub fn request_key(request: String) -> Result(Key, key.KeyError) {
  decisions.key("payout:" <> request)
}

/// The occurrence a job names by its id: a key, as the record gave it.
fn occurrence_key(id: String) -> Result(Key, String) {
  decisions.key(id)
  |> result.map_error(fn(error) {
    "not an occurrence key: " <> key.describe(error)
  })
}

/// Go on with `found`, or discard the job with why it found nothing.
fn result_or_discarded(
  found: Result(a, String),
  next: fn(a) -> worker.Response(String, String),
) -> worker.Response(String, String) {
  case found {
    Ok(value) -> next(value)
    Error(detail) -> worker.Discarded(detail)
  }
}

/// The longest request id `request` accepts, in bytes.
pub const max_request_id_bytes = 64

/// Why `request` did not answer that it took a request. Each refusal but
/// `Unsure` recorded, expected and queued nothing.
pub type NotRequested {
  /// The request's id is longer than `max_request_id_bytes`.
  IdTooLong
  /// The request's id cannot name its record: it holds U+0000.
  IdNotAKey(reason: String)
  /// The marketplace has no order with the id the request names.
  UnknownOrder(order: String)
  /// The order is not the request's seller's: `seller` asked about an
  /// order another seller sold.
  OrderOfAnotherSeller(order: String, seller: String)
  /// A request was already taken under this id for another seller, order,
  /// text or requester. The request first taken stands.
  IdOfAnotherRequest(id: String)
  /// Another request for the order is open or was paid. A dispute owes its
  /// seller once; a request that ends unpaid frees its order.
  OrderAlreadyRequested(order: String)
  /// A store failed, or its answer to the commit was lost: the request
  /// may or may not be recorded. Nothing says the request is wrong, and
  /// sending the same request again is safe, since a request is taken
  /// once per id.
  Unsure(detail: String)
}

pub fn describe_not_requested(refusal: NotRequested) -> String {
  case refusal {
    IdTooLong -> "a request id is at most 64 bytes"
    IdNotAKey(reason:) -> "the request id names no record: " <> reason
    UnknownOrder(order:) -> "there is no order " <> order
    OrderOfAnotherSeller(order:, seller:) ->
      "order " <> order <> " is not an order of seller " <> seller
    OrderAlreadyRequested(order:) ->
      "order " <> order <> " already has a payout request open or paid"
    IdOfAnotherRequest(id:) ->
      "request id " <> id <> " was already taken by another request"
    Unsure(detail:) ->
      "the request may or may not be recorded; send it again: " <> detail
  }
}

/// Record a request, expect a payout for it until its deadline, and queue
/// its agent, in one transaction: from then on the record knows the payout
/// is in flight, and an event that makes it stale supersedes it even before
/// the agent proposes. The deadline is `expected_for` after now, and
/// finance decides the payout by the same instant. A record with no payout
/// by then lapses (its wake-up, or the next try on it), one whose runs
/// all failed (`Deps.tries`) is given up, and one whose agent job ended for
/// good is abandoned (`agent_worker`); in each case the settlement follower
/// tells the seller, so every request ends, whatever became of its agent's
/// runs and of its agent job.
///
/// A request is taken only for an order of its own seller: the order must
/// exist and its seller be the request's. The check and the writes are one
/// transaction, so a refusal records, expects and queues nothing. The read
/// does not lock the order or isolate it from other writers; an order's
/// seller does not change here, so none is needed. The policy's signals
/// are read from that order's dispute, so a request that named another
/// seller's order would be paid on that seller's dispute. A request id over
/// `max_request_id_bytes` is refused too.
///
/// A request costs model runs, not only one. A run that answers without
/// proposing, or stops, is a failed try, and the job's next delivery
/// drives a fresh run: up to `Deps.tries` runs (twenty in the application)
/// of at most six model turns each, unless the request's deadline ends it
/// first. The request's text is in the model's prompt, so
/// whoever writes it can steer the model to answer instead of proposing
/// and make a request cost that much.
///
/// One request holds an order until it ends unpaid, so a dispute is paid
/// at most once: a request for an order another request holds, open or
/// paid, is refused, and of two sent at once for one order one is taken
/// (`db.put_request`). The follower and the report free the order of a
/// request that ends unpaid (`db.free_order`).
///
/// `requested_by` is recorded as given and is whom the desk keeps from
/// deciding the payout. Nothing here authenticates it, or that the caller
/// may ask for this seller: the caller of this function does.
pub fn request(
  deps: Deps,
  request: domain.Request,
  requested_by requested_by: String,
) -> Result(Nil, NotRequested) {
  use Nil <- result.try(
    case string.byte_size(request.id) <= max_request_id_bytes {
      True -> Ok(Nil)
      False -> Error(IdTooLong)
    },
  )
  use key <- result.try(
    request_key(request.id)
    |> result.map_error(fn(error) { IdNotAKey(key.describe(error)) }),
  )
  decisions_postgres.transaction_with(deps.pool, fn(tx) {
    let conn = decisions_postgres.connection(tx)
    // A taken id is compared first: a request reusing it is another
    // request, whatever order it names, and the same request sent again
    // was taken with its expectation and its job, which stay as they are.
    use taken <- result.try(
      taken_as(conn, request, requested_by)
      |> result.map_error(decisions_postgres.Own),
    )
    case taken {
      True -> Ok(Nil)
      False -> take(deps, tx, key, request, requested_by)
    }
  })
  |> result.map_error(fn(failure) {
    case failure {
      decisions_postgres.LibraryFailed(failure) ->
        Unsure(decisions_postgres.describe(failure))
      decisions_postgres.OwnFailed(refusal) -> refusal
    }
  })
}

/// Whether the request's id is taken by this same request (the same
/// seller, order, text and requester): `False` when the id is free, and a
/// refusal when another request holds it.
fn taken_as(
  conn: pog.Connection,
  request: domain.Request,
  requested_by: String,
) -> Result(Bool, NotRequested) {
  case db.request(conn, request.id) {
    Ok(#(stored, by)) if stored == request && by == requested_by -> Ok(True)
    Ok(_) -> Error(IdOfAnotherRequest(id: request.id))
    Error(db.NotFound(_)) -> Ok(False)
    Error(error) -> Error(Unsure(db.describe(error)))
  }
}

/// Take a request whose id was free when `request` looked: check its
/// order, record it, and admit its payout's expectation with its agent's
/// job (`decisions.admit`). A request with the same id recorded meanwhile
/// by another transaction is answered as `taken_as` would have answered
/// it, and nothing more is written.
fn take(
  deps: Deps,
  tx: decisions_postgres.Tx,
  key: Key,
  request: domain.Request,
  requested_by: String,
) -> Result(Nil, decisions_postgres.BodyFailure(NotRequested)) {
  let conn = decisions_postgres.connection(tx)
  use Nil <- result.try(
    own_order(conn, request) |> result.map_error(decisions_postgres.Own),
  )
  use stored <- result.try(
    db.put_request(conn, request, requested_by)
    |> result.map_error(fn(e) { decisions_postgres.Own(Unsure(db.describe(e))) }),
  )
  case stored {
    db.Recorded -> {
      let deadline = timestamp.add(timestamp.system_time(), deps.expected_for)
      let expectation =
        decisions.expectation(
          trigger: Trigger("request", request.id),
          about: Subject("seller", request.seller),
          recommend_by: decisions.At(deadline),
          tries: deps.tries,
        )
        |> decisions.decided_by(at: deadline)
      decisions.admit(payouts(deps), tx, key:, expectation:, enqueue: fn() {
        submit(deps, conn, agent_worker(deps), request.id, request.id, None)
      })
      |> result.replace(Nil)
      |> result.map_error(fn(error) {
        case error {
          decisions.AdmitRefused(refusal) -> decisions_postgres.Desk(refusal)
          decisions.EnqueueFailed(detail) ->
            decisions_postgres.Own(Unsure(detail))
        }
      })
    }
    db.AlreadyTaken(request: stored, requested_by: by)
      if stored == request && by == requested_by
    -> Ok(Nil)
    db.AlreadyTaken(..) ->
      Error(decisions_postgres.Own(IdOfAnotherRequest(id: request.id)))
    db.OrderHeld ->
      Error(decisions_postgres.Own(OrderAlreadyRequested(order: request.order)))
  }
}

/// The request's order exists and is its seller's.
fn own_order(
  conn: pog.Connection,
  request: domain.Request,
) -> Result(Nil, NotRequested) {
  case db.order(conn, request.order) {
    Ok(order) if order.seller == request.seller -> Ok(Nil)
    Ok(_) ->
      Error(OrderOfAnotherSeller(order: request.order, seller: request.seller))
    Error(db.NotFound(_)) -> Error(UnknownOrder(order: request.order))
    Error(error) -> Error(Unsure(db.describe(error)))
  }
}

// -- payout.agent -------------------------------------------------------------------

/// Drive a request's agent and admit its gated call: the `payout.agent`
/// job's handler. Each delivery takes the record's try (`decisions.attempt`)
/// and drives the run its number names, so it is safe to run twice, at once
/// or in turn: the record keeps one failure per number and its first
/// recommendation, and a run that already handed its call over is read,
/// not run again. A request whose payout was recommended, or ended before
/// the agent proposed, is not driven; one superseded while it drove is not
/// filed, and its run has already ended.
///
/// A failed try with tries left delivers the job again without counting
/// one of its Grind attempts: the expectation's tries end the request,
/// given up with the last failure. A delivery that crashed is replayed
/// after its lease expires. Whatever ends the job for good abandons the
/// request's key (`agent_worker`).
pub fn propose(
  deps: Deps,
  conn: pog.Connection,
  request_id: String,
) -> worker.Response(String, String) {
  case db.request(conn, request_id) {
    Error(db.NotFound(_) as error) -> worker.Discarded(db.describe(error))
    Error(error) -> worker.Failed(db.describe(error))
    Ok(#(request, requested_by)) ->
      case request_key(request.id) {
        Error(error) -> worker.Discarded(key.describe(error))
        Ok(key) ->
          case
            decisions_postgres.transaction(deps.pool, decisions.attempt(
              payouts(deps),
              _,
              key:,
            ))
          {
            Ok(decisions.Open(attempt)) ->
              drive_and_admit(deps, conn, request, requested_by, attempt)
            Ok(standing) -> stood(standing)
            // Without the record the job cannot tell which run is this
            // try's: driving the first one again could repeat a failure.
            Error(error) ->
              worker.Failed(
                "the request's record was not read: "
                <> decisions_postgres.describe(error),
              )
          }
      }
  }
}

/// What the job answers once its try is settled, or found settled: done
/// for a payout recommended or ended, and delivered again after `backoff`,
/// without a counted attempt, while a try is open: the try before it
/// failed. The settlement follower tells the
/// seller how a payout ended.
fn stood(
  standing: decisions.Standing(Payout),
) -> worker.Response(String, String) {
  case standing {
    decisions.Recommended(known) ->
      worker.Succeeded(decisions.key_to_string(known.id))
    decisions.Ended(cause) -> worker.Succeeded(ended_before(cause))
    decisions.Open(next) ->
      worker.Snoozed(
        backoff(decisions.attempt_number(next) - 1),
        "the try failed; try "
          <> int.to_string(decisions.attempt_number(next))
          <> " is open",
      )
  }
}

/// How a payout ended before the agent proposed.
fn ended_before(cause: ending.ExpiryCause) -> String {
  case cause {
    ending.Superseded(_) -> "superseded before the agent proposed"
    ending.DeadlinePassed -> "its deadline passed before the agent proposed"
    ending.GaveUp(failure) ->
      "given up after its last try: " <> decisions_model.describe(failure.cause)
    ending.Abandoned(reason) ->
      "abandoned before the agent proposed: " <> reason
    // Only a bundle recalls, and only an occurrence it handed over.
    ending.Recalled ->
      "ended before the agent proposed: " <> ending.describe(cause)
  }
}

fn drive_and_admit(
  deps: Deps,
  conn: pog.Connection,
  request: domain.Request,
  requested_by: String,
  attempt: decisions.Attempt,
) -> worker.Response(String, String) {
  let session =
    Session(
      request: request.id,
      seller: request.seller,
      db: conn,
      settled: None,
    )
  // The try's number names its run: try 1 drives the request's first run,
  // and each failed try leaves its run behind for the next.
  let run =
    payout_agent.run_id(request.id, decisions.attempt_number(attempt) - 1)
  case
    payout_agent.drive(
      deps.runs,
      deps.agent,
      session,
      id: run,
      prompt: payout_agent.prompt(request),
      within: duration.seconds(10),
    )
  {
    // The run ended with an answer and handed no proposal over: nothing
    // to wait for from it. The try failed, and a fresh run follows.
    Ok(payout_agent.Answered(reply)) ->
      failed(
        deps,
        attempt,
        "the run answered without proposing: " <> reply.message,
      )
    Ok(payout_agent.HandedOver(call:, snapshot:)) ->
      admit(deps, request, requested_by, attempt, call, snapshot)
    // Another delivery, or a node that died, still holds the run: a
    // counted attempt, so a run that never rests ends the job.
    Error(payout_agent.StillWorking) ->
      worker.Failed("the run is still working")
    Error(payout_agent.RunsUnavailable(detail)) -> worker.Failed(detail)
    Error(payout_agent.RunStopped(detail)) -> failed(deps, attempt, detail)
  }
}

/// Settle a try whose run will hand nothing over as failed. The record
/// keeps one failed attempt per try's number, so of deliveries that race to
/// settle one run's failure, one writes it and the others find it there;
/// until it is written, the next delivery takes the same try and finds the
/// same run. The last try's failure gives the request up.
fn failed(
  deps: Deps,
  attempt: decisions.Attempt,
  detail: String,
) -> worker.Response(String, String) {
  deps.before_failure()
  case
    decisions_postgres.transaction(deps.pool, decisions.settle(
      payouts(deps),
      _,
      attempt:,
      with: decisions.Failed(
        decisions_model.failure(decisions_model.Declined(detail)),
      ),
    ))
  {
    Ok(standing) -> stood(standing)
    Error(error) ->
      worker.Failed(
        "the failed try was not recorded: "
        <> decisions_postgres.describe(error),
      )
  }
}

/// Why the admitting transaction rolled back, apart from the desk's own
/// refusals. Each is the store failing, so the attempt counts and the job
/// tries again after `backoff`.
type NotAdmitted {
  /// The evidence store did not keep a read's content.
  EvidenceNotKept(read: vocabulary.Ref, reason: String)
  /// The evidence store did not give back a read's content it had kept.
  EvidenceNotRead(read: vocabulary.Ref, reason: String)
  /// The application's own row was not written.
  RowNotWritten(db.DbError)
}

fn describe_not_admitted(error: NotAdmitted) -> String {
  case error {
    EvidenceNotKept(read:, reason:) ->
      "the evidence of "
      <> read.kind
      <> "("
      <> read.id
      <> ") was not kept: "
      <> reason
    EvidenceNotRead(read:, reason:) ->
      "the evidence of "
      <> read.kind
      <> "("
      <> read.id
      <> ") was not read: "
      <> reason
    RowNotWritten(error) -> db.describe(error)
  }
}

/// Settle the try with the call its run handed over, in one transaction:
/// derive the reads its model received from the run's record, keep their
/// content as evidence, and recommend the payout with them and the signals
/// computed from them; or, for a call that cannot be filed, settle the try
/// as failed. Safe to deliver again, at once or in turn: the evidence is
/// named by its digest, and the record keeps one failure per try and its
/// first recommendation.
///
/// A failed try ends nothing while tries are left. The next delivery's try
/// has the next number, so it starts the request's next run, which is what
/// cures each cause: a call whose arguments are not a proposal (an amount
/// and a reason) was handed over by another version's proposal, a read
/// that is not its tool's value (`domain.readable`) was made by another
/// version's tool, and a run that holds two contents for one read was
/// touched by a Fabric 0.7 node. The request ends by a payout, at its
/// deadline, or given up after its last try.
fn admit(
  deps: Deps,
  request: domain.Request,
  requested_by: String,
  attempt: decisions.Attempt,
  call: payout_agent.Handed,
  snapshot: run.Snapshot(Reply),
) -> worker.Response(String, String) {
  deps.before_admit()
  let #(ref, _) = db.request_document(request)
  let context = Manifest(refs: [ref], renderer: "payout-1")
  let reads = [
    decisions_fabric.read(domain.order_read()),
    decisions_fabric.read(domain.dispute_read()),
    decisions_fabric.read(domain.history_read()),
  ]
  case decisions_fabric.received(snapshot, reads:) {
    // `drive` hands over only a run that ended, and the three reads are
    // three tools, so neither refusal is reached.
    Error(decisions_fabric.NotFinished) ->
      worker.Failed("the handed-over run has not finished")
    Error(decisions_fabric.ListedTwice(name:)) ->
      worker.Failed("the read " <> name <> " is listed twice")
    Ok(received) -> {
      // The payout the call asks for, when it is one: the signals compare
      // its amount with what the dispute owes.
      let asked = case snapshot.status {
        run.Finished(ended) ->
          payout_agent.proposed(request, ended) |> option.from_result
        _ -> None
      }
      let admitted =
        decisions_postgres.transaction_with(deps.pool, fn(tx) {
          let conn = decisions_postgres.connection(tx)
          use outcome <- result.try(
            decisions_fabric.outcome(
              received,
              output: payout_agent.proposed(request, _),
              by: call.by,
              signals: domain.signals(_, request, asked),
              proposing: fn(recommendation) {
                decisions.proposal(context:, recommending: recommendation)
                |> decisions.asked_by(requested_by)
                |> decisions.hanging_from(
                  FromRun(run.id_to_string(call.action.run)),
                )
              },
              keeping: db.evidence(),
              in: conn,
            )
            |> result.map_error(not_kept),
          )
          use outcome <- result.try(case outcome {
            decisions.Recommend(_) -> {
              use found <- result.map(unreadable(received, call.by, conn))
              case found {
                Some(failure) -> decisions.Failed(failure)
                None -> outcome
              }
            }
            _ -> Ok(outcome)
          })
          use standing <- result.try(
            decisions.settle(payouts(deps), tx, attempt:, with: outcome)
            |> decisions_postgres.desk,
          )
          case standing {
            decisions.Recommended(known) ->
              db.admitted(conn, request.id, decisions.key_to_string(known.id))
              |> result.replace(#(standing, outcome))
              |> result.map_error(fn(error) {
                decisions_postgres.Own(RowNotWritten(error))
              })
            _ -> Ok(#(standing, outcome))
          }
        })
      case admitted {
        Ok(#(decisions.Recommended(known), _)) -> {
          events.announce(
            request.id,
            events.Admitted,
            occurrence.status_name(known.status),
          )
          worker.Succeeded(decisions.key_to_string(known.id))
        }
        // The run holds two contents for one read, the call's arguments
        // are not a proposal, or a read is not its tool's value: the
        // record keeps the call as a failed attempt, and the job is
        // delivered again for the request's next run.
        Ok(#(decisions.Open(next), decisions.Failed(failure))) ->
          worker.Snoozed(
            backoff(decisions.attempt_number(next) - 1),
            unfiled(failure.cause),
          )
        // The seller's account was suspended while the agent worked, the
        // request's deadline passed, or this was its last try: the payout
        // ended before it began. The run already ended with its handover,
        // so nothing waits on it; the settlement follower tells the seller.
        Ok(#(standing, _)) -> stood(standing)
        // A refusal no delivery changes ends the job, and with it the
        // request's key (`agent_worker`).
        Error(decisions_postgres.LibraryFailed(decisions_postgres.Refused(
          refusal,
        ))) ->
          case decisions.disposition(refusal) {
            decisions.Transient | decisions.Retry ->
              worker.Failed(decisions.describe(refusal))
            decisions.Poisoned | decisions.Final ->
              worker.Discarded(decisions.describe(refusal))
          }
        // The store failed: a counted attempt.
        Error(decisions_postgres.LibraryFailed(failure)) ->
          worker.Failed(decisions_postgres.describe(failure))
        Error(decisions_postgres.OwnFailed(error)) ->
          worker.Failed(describe_not_admitted(error))
      }
    }
  }
}

fn not_kept(
  failed: decisions_fabric.EvidenceFailed,
) -> decisions_postgres.BodyFailure(NotAdmitted) {
  decisions_postgres.Own(EvidenceNotKept(
    read: failed.read,
    reason: failed.reason,
  ))
}

/// The failure of a recommendation whose reads are not each its tool's
/// value (`domain.readable`), or `None` when they are: the failure keeps
/// the reads as the run recorded them. The contents are read back from the
/// evidence `outcome` just kept. `outcome` gives a recommendation's reads
/// only inside its proposal, so they are taken from the failure it gives
/// for an output that does not decode, which carries the same reads and
/// keeps no more evidence.
fn unreadable(
  received: decisions_fabric.Received(Reply),
  by: vocabulary.Recommender,
  conn: pog.Connection,
) -> Result(
  Option(decisions_model.Failure),
  decisions_postgres.BodyFailure(NotAdmitted),
) {
  use probed <- result.try(
    decisions_fabric.outcome(
      received,
      output: fn(_) { Error(decisions_model.Declined("only the reads")) },
      by:,
      signals: fn(_) { [] },
      proposing: decisions.proposal(
        context: Manifest(refs: [], renderer: ""),
        recommending: _,
      ),
      keeping: db.evidence(),
      in: conn,
    )
    |> result.map_error(not_kept),
  )
  case probed {
    decisions.Failed(decisions_model.Failure(reads:, ..)) -> {
      use contents <- result.map(
        list.try_map(vocabulary.received(reads), fn(read) {
          db.evidence().get(conn, read)
          |> result.map(fn(content) { #(read, content) })
          |> result.map_error(fn(reason) {
            decisions_postgres.Own(EvidenceNotRead(read:, reason:))
          })
        }),
      )
      case domain.readable(contents) {
        Ok(Nil) -> None
        Error(cause) ->
          Some(decisions_model.Failure(cause:, evidence: [], reads:))
      }
    }
    // Unreachable: the output above never decodes.
    _ -> Ok(None)
  }
}

fn unfiled(cause: decisions_model.Cause) -> String {
  "not filed: " <> decisions_model.describe(cause)
}

// -- The settlement follower -----------------------------------------------------------

/// What follows a payout's settlement, in the transaction that marks the
/// notice delivered: a released payout is paid; any other outcome is told.
pub fn follower(deps: Deps) -> decisions_postgres.Follower {
  #(domain.payout_point_name, fn(tx, id) {
    case decisions.read(payouts(deps), tx, occurrence: id) {
      Ok(known) ->
        follow(
          deps,
          decisions_postgres.connection(tx),
          decisions.key_to_string(id),
          known,
        )
      // Ended before the agent proposed: by a newer event, at the
      // request's deadline, given up after its last try, or abandoned when
      // its agent job ended for good. There is no occurrence and no
      // handed-over call to continue from, so the seller is told here,
      // once.
      Error(decisions.EndedBefore(cause)) ->
        tell_ended_before(
          decisions_postgres.connection(tx),
          id,
          ended_truth(cause),
        )
      Error(refusal) -> Error(decisions.DeskRefused(refusal))
    }
  })
}

/// What the seller is told of a payout that ended before its agent
/// proposed.
fn ended_truth(cause: ending.ExpiryCause) -> domain.Truth {
  case cause {
    ending.Superseded(event:) -> domain.Superseded(event)
    ending.DeadlinePassed -> domain.Expired
    ending.GaveUp(_) | ending.Abandoned(_) -> domain.NotProposed
    // Only a bundle recalls, and only an occurrence it handed over.
    ending.Recalled -> domain.Expired
  }
}

/// The request whose payout the record under `key` is (`request_key`).
/// The prefix is taken off by its bytes: a request id that begins with a
/// combining mark joins the prefix's last grapheme, so counting graphemes
/// would take part of the id with it.
pub fn request_of_key(key: Key) -> Result(String, Nil) {
  case bit_array.from_string(decisions.key_to_string(key)) {
    <<"payout:":utf8, request:bytes>> -> bit_array.to_string(request)
    _ -> Error(Nil)
  }
}

fn tell_ended_before(
  tx: pog.Connection,
  record: Key,
  truth: domain.Truth,
) -> Result(Nil, decisions.HandlerFailure) {
  let key = decisions.key_to_string(record)
  let failed = fn(detail) { decisions.ApplicationFailed(detail) }
  use request_id <- result.try(
    request_of_key(record)
    |> result.replace_error(failed("not a payout key: " <> key)),
  )
  use #(request, _) <- result.try(
    db.request(tx, request_id)
    |> result.map_error(fn(e) { failed(db.describe(e)) }),
  )
  use Nil <- result.try(
    db.free_order(tx, request_id)
    |> result.map_error(fn(e) { failed(db.describe(e)) }),
  )
  use first <- result.map(
    db.tell(
      tx,
      key,
      db.Told(
        seller: request.seller,
        outcome: domain.outcome_name(truth),
        message: domain.plain_message(request.seller, truth),
        from_agent: False,
        agent_message: "",
      ),
    )
    |> result.map_error(fn(e) { failed(db.describe(e)) }),
  )
  case first {
    True -> events.announce(request_id, events.Told, domain.outcome_name(truth))
    False -> Nil
  }
}

fn follow(
  deps: Deps,
  tx: pog.Connection,
  id: String,
  known: Occurrence(Payout),
) -> Result(Nil, decisions.HandlerFailure) {
  {
    use request <- result.try(
      db.request_of(tx, id)
      |> result.map_error(fn(e) { decisions.ApplicationFailed(db.describe(e)) }),
    )
    events.announce(
      request,
      events.Settled,
      occurrence.status_name(known.status),
    )
    case known.status {
      occurrence.Released(..) ->
        submit(deps, tx, pay_worker(deps), id, request, None)
        |> result.map_error(decisions.ApplicationFailed)
      // Settled without a release: nothing will be paid, and the order is
      // free for another request.
      _ -> {
        use Nil <- result.try(
          db.free_order(tx, request)
          |> result.map_error(fn(e) {
            decisions.ApplicationFailed(db.describe(e))
          }),
        )
        submit(deps, tx, tell_worker(deps), id, request, None)
        |> result.map_error(decisions.ApplicationFailed)
      }
    }
  }
}

// -- payout.pay -------------------------------------------------------------------------

fn pay(
  deps: Deps,
  conn: pog.Connection,
  id: String,
) -> worker.Response(String, String) {
  let handler = process.self()
  let found = {
    use occurrence <- result.try(occurrence_key(id))
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence:,
      ))
      |> result.map_error(decisions_postgres.describe),
    )
    use key <- result.try(case known.status {
      occurrence.Released(key:, ..) -> Ok(key)
      _ -> Error("the occurrence is not released")
    })
    db.instruction(conn, key) |> result.map_error(db.describe)
  }
  case found {
    Error(detail) -> worker.Discarded(detail)
    Ok(instruction) -> {
      let wdeps =
        workflow.Deps(
          db: conn,
          provider: deps.provider,
          sagas: deps.sagas,
          provider_timeout_ms: deps.provider_timeout_ms,
          after_paid: fn() { deps.after_paid(handler) },
        )
      case
        workflow.start(wdeps, instruction)
        |> result.try(durable.drive(_, timeout: duration.seconds(30)))
      {
        Ok(execution.Completed(receipt))
        | Ok(execution.CompletedWithUnknownEffects(receipt, _)) ->
          settle(
            deps,
            id,
            Performed(workflow.receipt(instruction.release_key, receipt)),
          )
        Ok(execution.Failed(
          cause: execution.StepFailed(error: workflow.Declined(reason), ..),
          ..,
        )) -> settle(deps, id, NotPerformed(reason))
        Ok(execution.Unresolved(failure:, ..)) ->
          uncertain(deps, id, case failure {
            saga.Returned(error) -> workflow.describe_fault(error)
            saga.Crashed(crash) -> "crashed: " <> crash.reason
            saga.TimedOut -> "timed out"
          })
        Ok(other) -> uncertain(deps, id, string.inspect(other))
        Error(error) ->
          case durable.error_kind(error) {
            // Another runner holds the execution, or it was interrupted:
            // its checkpoint is intact, so drive it again shortly.
            durable.Busy | durable.Transient ->
              worker.Snoozed(
                duration.milliseconds(300),
                durable.describe_error(error),
              )
            _ -> uncertain(deps, id, durable.describe_error(error))
          }
      }
    }
  }
}

/// Report a known effect and queue the telling, in one transaction.
fn settle(
  deps: Deps,
  id: String,
  effect: Effect,
) -> worker.Response(String, String) {
  report_then(deps, id, effect, tell_worker(deps), None)
}

/// Report that nobody knows yet, and queue the lookup that settles it.
fn uncertain(
  deps: Deps,
  id: String,
  reason: String,
) -> worker.Response(String, String) {
  report_then(
    deps,
    id,
    Uncertain(reason),
    reconcile_worker(deps),
    Some(duration.milliseconds(200)),
  )
}

/// What may stop reporting an effect beside the desk's own refusal.
type ReportError {
  NoRequest(db.DbError)
  NotQueued(reason: String)
  /// The order of a payout that was not paid was not given up.
  NotFreed(db.DbError)
}

/// Report `effect` and queue `next` for the occurrence, in one transaction.
fn report_then(
  deps: Deps,
  id: String,
  effect: Effect,
  next: Worker(String, String, String),
  after: Option(duration.Duration),
) -> worker.Response(String, String) {
  use occurrence <- result_or_discarded(occurrence_key(id))
  let reported =
    decisions_postgres.transaction_with(deps.pool, fn(tx) {
      use request <- result.try(
        db.request_of(decisions_postgres.connection(tx), id)
        |> result.map_error(fn(e) { decisions_postgres.Own(NoRequest(e)) }),
      )
      use _ <- result.try(
        decisions.report(payouts(deps), tx, occurrence:, effect:)
        |> decisions_postgres.desk,
      )
      // A released payout the provider did not pay frees its order.
      use Nil <- result.try(case effect {
        NotPerformed(..) ->
          db.free_order(decisions_postgres.connection(tx), request)
          |> result.map_error(fn(e) { decisions_postgres.Own(NotFreed(e)) })
        Performed(..) | Uncertain(..) -> Ok(Nil)
      })
      use Nil <- result.try(
        submit(
          deps,
          decisions_postgres.connection(tx),
          next,
          id,
          request,
          after,
        )
        |> result.map_error(fn(e) { decisions_postgres.Own(NotQueued(e)) }),
      )
      Ok(request)
    })
  case reported {
    Ok(request) -> {
      events.announce(
        request,
        case effect {
          Performed(..) -> events.Paid
          NotPerformed(..) -> events.NotPaid
          Uncertain(..) -> events.Uncertain
        },
        case effect {
          Performed(receipt:) -> receipt.revision
          NotPerformed(reason:) | Uncertain(reason:) -> reason
        },
      )
      worker.Succeeded("reported")
    }
    Error(decisions_postgres.LibraryFailed(decisions_postgres.Refused(refusal))) ->
      case decisions.disposition(refusal) {
        decisions.Transient | decisions.Retry ->
          worker.Snoozed(
            duration.milliseconds(200),
            decisions.describe(refusal),
          )
        decisions.Poisoned | decisions.Final ->
          worker.Discarded(decisions.describe(refusal))
      }
    Error(decisions_postgres.LibraryFailed(failure)) ->
      worker.Snoozed(
        duration.milliseconds(200),
        decisions_postgres.describe(failure),
      )
    Error(decisions_postgres.OwnFailed(NoRequest(error))) ->
      worker.Discarded(db.describe(error))
    Error(decisions_postgres.OwnFailed(NotQueued(reason))) ->
      worker.Snoozed(duration.milliseconds(200), reason)
    Error(decisions_postgres.OwnFailed(NotFreed(error))) ->
      worker.Snoozed(duration.milliseconds(200), db.describe(error))
  }
}

// -- payout.reconcile -------------------------------------------------------------------

/// Ask the provider what happened under the release key; never pay again.
/// A payment it holds is posted; one it does not hold releases the
/// reservation, and the latest report says so.
fn reconcile(
  deps: Deps,
  conn: pog.Connection,
  id: String,
) -> worker.Response(String, String) {
  let key = {
    use occurrence <- result.try(occurrence_key(id))
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence:,
      ))
      |> result.map_error(decisions_postgres.describe),
    )
    case known.status {
      occurrence.Released(key:, ..) -> Ok(key)
      _ -> Error("the occurrence is not released")
    }
  }
  case key {
    Error(detail) -> worker.Discarded(detail)
    Ok(key) ->
      case provider.lookup(deps.provider, key) {
        provider.Found(receipt) ->
          case db.post(conn, key, receipt) {
            Ok(Nil) ->
              settle(deps, id, Performed(workflow.receipt(key, receipt)))
            Error(error) ->
              worker.Snoozed(duration.milliseconds(200), db.describe(error))
          }
        provider.NotFound ->
          case db.release(conn, key) {
            Ok(Nil) ->
              settle(
                deps,
                id,
                NotPerformed(
                  "the provider holds no payment under the release key",
                ),
              )
            Error(error) ->
              worker.Snoozed(duration.milliseconds(200), db.describe(error))
          }
      }
  }
}

// -- payout.tell ------------------------------------------------------------------------

/// Tell the seller a settled payout: the `payout.tell` job's handler. The
/// follow-on run is a fresh run built from the world as it is, with the
/// recorded outcome in its prompt; the handed-over run is never continued.
/// Safe to run twice: the follow-on run is found by the request, and the
/// seller is told once.
pub fn tell(
  deps: Deps,
  conn: pog.Connection,
  id: String,
) -> worker.Response(String, String) {
  let found = {
    use occurrence <- result.try(occurrence_key(id))
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence:,
      ))
      |> result.map_error(decisions_postgres.describe),
    )
    use truth <- result.try(
      domain.truth_of(known) |> option.to_result("the outcome is not known yet"),
    )
    use request <- result.try(
      db.request_of(conn, id) |> result.map_error(db.describe),
    )
    use #(request, _) <- result.try(
      db.request(conn, request) |> result.map_error(db.describe),
    )
    Ok(#(known, truth, request))
  }
  case found {
    Error(detail) -> worker.Discarded(detail)
    Ok(#(known, truth, request)) -> {
      let session =
        Session(
          request: request.id,
          seller: known.subject.id,
          db: conn,
          settled: Some(truth),
        )
      case
        payout_agent.tell(
          deps.runs,
          deps.agent,
          session,
          request:,
          truth:,
          within: duration.seconds(10),
        )
      {
        Ok(payout_agent.Answered(reply)) ->
          deliver(conn, known, Some(reply)) |> answered("told")
        // The follow-on run ended without an answer: the application tells
        // the seller from the record alone.
        Ok(payout_agent.HandedOver(..)) | Error(payout_agent.RunStopped(_)) ->
          deliver(conn, known, None) |> answered("told without the agent")
        Error(payout_agent.StillWorking) ->
          worker.Snoozed(duration.milliseconds(300), "the run is not done")
        Error(payout_agent.RunsUnavailable(detail)) ->
          worker.Snoozed(duration.milliseconds(300), detail)
      }
    }
  }
}

/// The tell job's answer once `deliver` ran: it succeeds only when the
/// seller's reply is stored. Otherwise it snoozes, and the next delivery
/// finds the follow-on run and stores the reply.
fn answered(
  delivered: Result(db.Told, Undelivered),
  done: String,
) -> worker.Response(String, String) {
  case delivered {
    Ok(_) -> worker.Succeeded(done)
    Error(NotKnownYet) ->
      worker.Snoozed(duration.milliseconds(300), "the outcome is not known yet")
    Error(Failed(detail)) ->
      worker.Snoozed(
        duration.milliseconds(300),
        "the reply was not stored: " <> detail,
      )
  }
}

/// Why a reply was not delivered.
pub type Undelivered {
  /// The record does not say what happened yet: no reply is sent on the
  /// strength of a model's claim.
  NotKnownYet
  Failed(detail: String)
}

/// Tell the seller what the record says, once per payout. The agent's
/// reply is sent when it claims exactly the record's outcome and amount;
/// otherwise the application sends its own plain message and keeps the
/// agent's for review.
pub fn deliver(
  conn: pog.Connection,
  known: Occurrence(Payout),
  reply: Option(Reply),
) -> Result(db.Told, Undelivered) {
  use truth <- result.try(
    domain.truth_of(known) |> option.to_result(NotKnownYet),
  )
  let id = decisions.key_to_string(known.id)
  let seller = known.subject.id
  let told = case reply {
    Some(reply) ->
      case domain.is_truthful(reply, truth) {
        True ->
          db.Told(
            seller:,
            outcome: domain.outcome_name(truth),
            message: reply.message,
            from_agent: True,
            agent_message: reply.message,
          )
        False ->
          db.Told(
            seller:,
            outcome: domain.outcome_name(truth),
            message: domain.plain_message(seller, truth),
            from_agent: False,
            agent_message: reply.message,
          )
      }
    None ->
      db.Told(
        seller:,
        outcome: domain.outcome_name(truth),
        message: domain.plain_message(seller, truth),
        from_agent: False,
        agent_message: "",
      )
  }
  use first <- result.try(
    db.tell(conn, id, told)
    |> result.map_error(fn(e) { Failed(db.describe(e)) }),
  )
  case first {
    True -> {
      let request = db.request_of(conn, id) |> result.unwrap(id)
      events.announce(request, events.Told, told.outcome)
    }
    False -> Nil
  }
  Ok(told)
}
