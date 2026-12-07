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

import decisions.{type Desk, type Ordinary}
import decisions/model as decisions_model
import decisions/occurrence.{type Occurrence}
import decisions/vocabulary.{
  type Effect, Manifest, NotPerformed, ParentRun, Performed, Subject, Trigger,
  Uncertain,
}
import decisions_fabric
import decisions_postgres
import fabric/agent.{type Agent}
import fabric/run
import fabric/store.{type Store}
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import gleam/time/timestamp
import grind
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
    /// A fault point after a delivery chose a run that will hand nothing
    /// over (`prior` and `drive`), and before it records the failed
    /// attempt; `fn() { Nil }` otherwise.
    before_failure: fn() -> Nil,
    /// How long a request's payout is expected (`request`).
    expected_for: duration.Duration,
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
  let text = worker.codec(worker.infallible(json.string), decode.string)
  worker.responding(id, input: text, output: text, handle: fn(job, input) {
    handler(deps, worker.connection(job), input)
  })
  |> worker.with_error_codec(text)
  |> worker.with_queue(queue)
  |> worker.with_max_attempts(20)
  |> worker.with_retry_policy(fn(_, _) {
    worker.RetryAfter(duration.milliseconds(200))
  })
  // Every handler converges on what is recorded, so a lost one is replayed.
  |> worker.with_abandonment(worker.ReplayAfterLeaseExpiry(max_replays: 5))
}

pub fn agent_worker(deps: Deps) -> Worker(String, String, String) {
  define(deps, "payout.agent", propose)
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
/// tool call of the request's run admits nothing twice. The call's own
/// identity (run and action) is the occurrence's trigger and explanation.
/// A request id is at most 64 bytes, so the key, and the release key that
/// adds `release:` to it, stay well within the store's 255.
pub fn request_key(request: String) -> String {
  "payout:" <> request
}

/// The longest request id `request` accepts, in bytes.
pub const max_request_id_bytes = 64

/// Why `request` did not answer that it took a request. Each refusal but
/// `Unsure` recorded, expected and queued nothing.
pub type NotRequested {
  /// The request's id is longer than `max_request_id_bytes`.
  IdTooLong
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
/// the agent proposes. The deadline is `expected_for` after now. A record
/// with no payout by then lapses when its wake-up is delivered, and the
/// settlement follower tells the seller; so every request ends, whatever
/// became of its agent's runs and of its agent job, which Grind fails for
/// good once its attempts are spent.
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
/// proposing, or stops, is a failed attempt, and the job's next attempt
/// drives a fresh run: up to twenty runs of at most six model turns each,
/// one per attempt of the agent job (`define`), unless the request's
/// deadline ends it first. The request's text is in the model's prompt, so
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
      False -> take(deps, tx, request, requested_by)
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
/// order, record it, expect its payout and queue its agent. A request with
/// the same id recorded meanwhile by another transaction is answered as
/// `taken_as` would have answered it, and nothing more is written.
fn take(
  deps: Deps,
  tx: decisions_postgres.Tx,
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
      use Nil <- result.try(
        decisions.expect_until(
          payouts(deps),
          tx,
          key: request_key(request.id),
          trigger: Trigger("request", request.id),
          about: Subject("seller", request.seller),
          valid_until: timestamp.add(timestamp.system_time(), deps.expected_for),
        )
        |> decisions_postgres.desk,
      )
      submit(deps, conn, agent_worker(deps), request.id, request.id, None)
      |> result.map_error(fn(detail) { decisions_postgres.Own(Unsure(detail)) })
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
/// job's handler. Safe to run twice, at once or in turn: the run and the
/// occurrence are both found by the request, and a run that already handed
/// its call over is read, not run again. A request whose payout was
/// superseded before the agent proposed is not driven; one superseded
/// while it drove is refused at admission, and its run has already ended.
pub fn propose(
  deps: Deps,
  conn: pog.Connection,
  request_id: String,
) -> worker.Response(String, String) {
  case db.request(conn, request_id) {
    Error(error) -> worker.Discarded(db.describe(error))
    Ok(#(request, requested_by)) ->
      case prior(deps, request.id) {
        Ended(vocabulary.Superseded(_)) ->
          worker.Succeeded("superseded before the agent proposed")
        Ended(vocabulary.DeadlinePassed) ->
          worker.Succeeded("its deadline passed before the agent proposed")
        // Only a bundle recalls what it handed over, and none hands an
        // item to the payout point. A recalled payout would be ended as
        // the two above are, so it is not driven either.
        Ended(vocabulary.Recalled) ->
          worker.Succeeded("recalled before the agent proposed")
        Attempts(failed) ->
          drive_and_admit(deps, conn, request, requested_by, failed)
        // Without the record the job cannot tell which run is this
        // attempt's: driving the first one again could repeat a failure.
        Unread(detail) ->
          worker.Snoozed(
            duration.milliseconds(200),
            "the request's record was not read: " <> detail,
          )
      }
  }
}

/// What the request's record says before the agent is driven.
type Prior {
  /// The record ended before anything was proposed: a newer event superseded
  /// the payout, or a deadline of its own passed. No payout is expected with
  /// one today.
  Ended(cause: vocabulary.ExpiryCause)
  /// So many of the request's attempts failed before this one: runs that
  /// stopped or answered without proposing, and handed-over calls that
  /// could not be filed. The count
  /// numbers the next run (`payout_agent.run_id`), so an attempt on the
  /// record is a run that is never driven or admitted again.
  Attempts(failed: Int)
  /// The record could not be read.
  Unread(detail: String)
}

fn prior(deps: Deps, request: String) -> Prior {
  case
    decisions_postgres.transaction(deps.pool, decisions.read_record(
      payouts(deps),
      _,
      key: request_key(request),
    ))
  {
    Ok(decisions.NotBegun(pending)) ->
      case pending.ended {
        Some(cause) -> Ended(cause)
        None -> Attempts(list.length(pending.attempts))
      }
    Ok(decisions.Begun(known)) -> Attempts(list.length(known.attempts))
    Error(error) -> Unread(decisions_postgres.describe(error))
  }
}

/// What the job answers when the record refuses a write because it ended
/// before the agent proposed: its deadline passed, perhaps before its
/// wake-up was delivered, or a newer event superseded it. The job is done.
fn ended_before(
  failure: decisions_postgres.Failure,
) -> Result(worker.Response(String, String), Nil) {
  case failure {
    decisions_postgres.Refused(decisions.DeadlinePassedBefore(_)) ->
      Ok(worker.Succeeded("its deadline passed before the agent proposed"))
    decisions_postgres.Refused(decisions.SupersededBefore(_)) ->
      Ok(worker.Succeeded("superseded before the agent proposed"))
    _ -> Error(Nil)
  }
}

fn drive_and_admit(
  deps: Deps,
  conn: pog.Connection,
  request: domain.Request,
  requested_by: String,
  failed: Int,
) -> worker.Response(String, String) {
  {
    let session =
      Session(
        request: request.id,
        seller: request.seller,
        db: conn,
        settled: None,
      )
    let id = payout_agent.run_id(request.id, failed)
    case
      payout_agent.drive(
        deps.runs,
        deps.agent,
        session,
        id:,
        prompt: payout_agent.prompt(request),
        within: duration.seconds(10),
      )
    {
      // The run ended with an answer and handed no proposal over. A
      // request with a payout was filed from a run that did, so there is
      // nothing to admit. One without has nothing to wait for from this
      // run: it is a failed attempt, and a fresh run follows.
      Ok(payout_agent.Answered(reply)) ->
        case db.occurrence_of(conn, request.id) {
          Ok(Some(_)) -> worker.Succeeded("answered")
          Ok(None) ->
            failed_attempt(
              deps,
              request,
              failed,
              "the run answered without proposing: " <> reply.message,
            )
          Error(error) ->
            worker.Snoozed(duration.milliseconds(200), db.describe(error))
        }
      Ok(payout_agent.HandedOver(call:, snapshot:)) ->
        admit(deps, request, requested_by, call, snapshot)
      Error(payout_agent.StillWorking) ->
        worker.Snoozed(duration.milliseconds(200), "the run is working")
      Error(payout_agent.RunsUnavailable(detail)) ->
        worker.Snoozed(duration.milliseconds(200), detail)
      Error(payout_agent.RunStopped(detail)) ->
        failed_attempt(deps, request, failed, detail)
    }
  }
}

/// Keep a run that will hand nothing over as a failed attempt under the
/// request's key, beside its expectation, and fail the job. The record is
/// what counts the request's attempts (`prior`), so the job fails only once
/// the attempt is on it; until then the next delivery finds the same run.
///
/// The run is the one numbered `failed`, the count of attempts the record
/// held when this delivery read it. The attempt is appended only while the
/// record still holds that many: the read and the write share the key's
/// lock, so of deliveries that race to record one run's failure, one
/// appends it and the others find it there.
fn failed_attempt(
  deps: Deps,
  request: domain.Request,
  failed: Int,
  detail: String,
) -> worker.Response(String, String) {
  deps.before_failure()
  let key = request_key(request.id)
  case
    decisions_postgres.transaction(deps.pool, fn(tx) {
      use record <- result.try(decisions.read_record(payouts(deps), tx, key:))
      let attempts = case record {
        decisions.NotBegun(pending) -> pending.attempts
        decisions.Begun(known) -> known.attempts
      }
      case list.length(attempts) == failed {
        False -> Ok(attempts)
        True ->
          decisions.record_failure(
            payouts(deps),
            tx,
            key:,
            trigger: Trigger("request", request.id),
            about: Subject("seller", request.seller),
            failure: decisions_model.failure(decisions_model.Declined(detail)),
          )
      }
    })
  {
    Ok(_) -> worker.Failed(detail)
    Error(error) ->
      ended_before(error)
      |> result.lazy_unwrap(fn() {
        worker.Snoozed(
          duration.milliseconds(200),
          "the failed attempt was not recorded: "
            <> decisions_postgres.describe(error),
        )
      })
  }
}

/// Why the admitting transaction rolled back, apart from the desk's own
/// refusals. Each is the store failing, so the job waits and tries again.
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

/// What became of a handed-over call.
type Admitted {
  /// It is the request's occurrence.
  Filed(Occurrence(Payout))
  /// It could not be filed, and the record keeps it as a failed attempt.
  NotFiled(cause: decisions_model.Cause)
}

/// Admit the call a run handed over, in one transaction: derive the reads
/// its model received from the run's record, keep their content as
/// evidence, and recommend the payout with them and the signals computed
/// from them; or, for a call that cannot be filed, keep it as a failed
/// attempt, once, and fail the job. Safe to deliver again, at once or in
/// turn: the evidence is named by its digest, the occurrence by the
/// request, and the failed attempt by the call.
///
/// A failed attempt ends nothing. The next delivery counts it (`prior`)
/// and starts the request's next run, which is what cures each cause: a
/// call whose arguments are not a proposal (an amount and a reason) was
/// handed over by another version's proposal, a read that is not its
/// tool's value (`domain.readable`) was made by another version's tool, and
/// a run that holds two contents for one read was touched by a Fabric 0.7
/// node. The request ends by a payout or at its deadline.
fn admit(
  deps: Deps,
  request: domain.Request,
  requested_by: String,
  call: payout_agent.Handed,
  snapshot: run.Snapshot(Reply),
) -> worker.Response(String, String) {
  deps.before_admit()
  let #(ref, _) = db.request_document(request)
  let context = Manifest(refs: [ref], renderer: "payout-1")
  let key = request_key(request.id)
  let trigger = Trigger("tool_call", run.action_ref_to_string(call.action))
  let about = Subject("seller", request.seller)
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
          use admission <- result.try(
            decisions_fabric.recommendation(
              received,
              output: payout_agent.proposed(request, _),
              by: call.by,
              signals: domain.signals(_, request, asked),
              keeping: db.evidence(),
              in: conn,
            )
            |> result.map_error(fn(failed) {
              decisions_postgres.Own(EvidenceNotKept(
                read: failed.read,
                reason: failed.reason,
              ))
            }),
          )
          // The reads the recommendation carries, each with the content
          // just kept for it.
          use admission <- result.try(case admission {
            decisions_fabric.RecordFailure(_) -> Ok(admission)
            decisions_fabric.Recommend(recommendation) -> {
              use received <- result.map(
                list.try_map(
                  vocabulary.received(recommendation.reads),
                  fn(read) {
                    db.evidence().get(conn, read)
                    |> result.map(fn(content) { #(read, content) })
                    |> result.map_error(fn(reason) {
                      decisions_postgres.Own(EvidenceNotRead(read:, reason:))
                    })
                  },
                ),
              )
              case domain.readable(received) {
                Ok(Nil) -> admission
                // A read the run recorded is not a value its tool returns
                // now: the call is not filed, and the failed attempt keeps
                // the reads as recorded.
                Error(cause) ->
                  decisions_fabric.RecordFailure(decisions_model.Failure(
                    cause:,
                    evidence: [],
                    reads: recommendation.reads,
                  ))
              }
            }
          })
          case admission {
            decisions_fabric.Recommend(recommendation) -> {
              let proposal =
                decisions.proposal(
                  trigger:,
                  about:,
                  context:,
                  recommending: recommendation,
                )
                |> decisions.asked_by(requested_by)
                |> decisions.hanging_from(
                  ParentRun(run.id_to_string(call.action.run)),
                )
              use known <- result.try(
                decisions.recommend_once(payouts(deps), tx, key:, proposal:)
                |> decisions_postgres.desk,
              )
              db.admitted(conn, request.id, known.id)
              |> result.replace(Filed(known))
              |> result.map_error(fn(error) {
                decisions_postgres.Own(RowNotWritten(error))
              })
            }
            // The run holds two contents for one read, the call's
            // arguments are not a proposal, or a read is not its tool's
            // value. The record keeps the call as a failed attempt, and
            // the job fails as it does for a run that stopped.
            decisions_fabric.RecordFailure(failure) ->
              keep_unfiled(deps, tx, key, trigger, about, failure)
              |> result.replace(NotFiled(failure.cause))
              |> decisions_postgres.desk
          }
        })
      case admitted {
        Ok(Filed(known)) -> {
          events.announce(
            request.id,
            events.Admitted,
            occurrence.status_name(known.status),
          )
          worker.Succeeded(known.id)
        }
        Ok(NotFiled(cause)) -> worker.Failed(unfiled(cause))
        // The seller's account was suspended while the agent worked: the
        // payout is stale before it began. The run already ended with its
        // handover, so nothing waits on it; the settlement follower tells
        // the seller.
        // The same holds for a failed attempt written after the record's
        // own deadline, whose wake-up may not have been delivered yet.
        Error(decisions_postgres.LibraryFailed(failure)) ->
          ended_before(failure)
          |> result.lazy_unwrap(fn() {
            case failure {
              decisions_postgres.Refused(refusal) ->
                case decisions.disposition(refusal) {
                  decisions.Transient | decisions.Retry ->
                    worker.Snoozed(
                      duration.milliseconds(200),
                      decisions.describe(refusal),
                    )
                  decisions.Poisoned ->
                    worker.Discarded(decisions.describe(refusal))
                  decisions.Final -> worker.Failed(decisions.describe(refusal))
                }
              _ ->
                worker.Snoozed(
                  duration.milliseconds(200),
                  decisions_postgres.describe(failure),
                )
            }
          })
        Error(decisions_postgres.OwnFailed(error)) ->
          worker.Snoozed(
            duration.milliseconds(200),
            describe_not_admitted(error),
          )
      }
    }
  }
}

/// Keep a handed-over call that cannot be filed as a failed attempt under
/// the request's key, once, in the admitting transaction: its trigger is
/// the call, and an attempt with that trigger is not recorded again. The
/// read and the write share the key's lock, so two deliveries at once, or
/// one delivered again after it recorded the attempt and before it
/// answered, record one attempt.
fn keep_unfiled(
  deps: Deps,
  tx: decisions_postgres.Tx,
  key: String,
  trigger: vocabulary.Trigger,
  about: vocabulary.Subject,
  failure: decisions_model.Failure,
) -> Result(List(occurrence.Attempt), decisions.Refusal) {
  use record <- result.try(decisions.read_record(payouts(deps), tx, key:))
  let attempts = case record {
    decisions.NotBegun(pending) -> pending.attempts
    decisions.Begun(known) -> known.attempts
  }
  case list.any(attempts, fn(attempt) { attempt.trigger == trigger }) {
    True -> Ok(attempts)
    False ->
      decisions.record_failure(
        payouts(deps),
        tx,
        key:,
        trigger:,
        about:,
        failure:,
      )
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
      Ok(known) -> follow(deps, decisions_postgres.connection(tx), id, known)
      // Ended before the agent proposed, by a newer event or at the
      // request's deadline: there is no occurrence and no handed-over call
      // to continue from, so the seller is told here, once.
      Error(decisions.SupersededBefore(event:)) ->
        tell_ended_before(
          decisions_postgres.connection(tx),
          id,
          domain.Superseded(event),
        )
      Error(decisions.DeadlinePassedBefore(_)) ->
        tell_ended_before(decisions_postgres.connection(tx), id, domain.Expired)
      Error(refusal) -> Error(decisions.DeskRefused(refusal))
    }
  })
}

/// The request whose payout the record under `key` is (`request_key`).
pub fn request_of_key(key: String) -> Result(String, Nil) {
  case string.starts_with(key, "payout:") {
    True -> Ok(string.drop_start(key, 7))
    False -> Error(Nil)
  }
}

fn tell_ended_before(
  tx: pog.Connection,
  key: String,
  truth: domain.Truth,
) -> Result(Nil, decisions.HandlerFailure) {
  let failed = fn(detail) { decisions.ApplicationFailed(detail) }
  use request_id <- result.try(
    request_of_key(key)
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
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence: id,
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
  let reported =
    decisions_postgres.transaction_with(deps.pool, fn(tx) {
      use request <- result.try(
        db.request_of(decisions_postgres.connection(tx), id)
        |> result.map_error(fn(e) { decisions_postgres.Own(NoRequest(e)) }),
      )
      use _ <- result.try(
        decisions.report(payouts(deps), tx, occurrence: id, effect:)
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
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence: id,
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
    use known <- result.try(
      decisions_postgres.transaction(deps.pool, decisions.read(
        payouts(deps),
        _,
        occurrence: id,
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
    db.tell(conn, known.id, told)
    |> result.map_error(fn(e) { Failed(db.describe(e)) }),
  )
  case first {
    True -> {
      let request = db.request_of(conn, known.id) |> result.unwrap(known.id)
      events.announce(request, events.Told, told.outcome)
    }
    False -> Nil
  }
  Ok(told)
}
