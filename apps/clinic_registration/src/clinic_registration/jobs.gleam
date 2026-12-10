//// The work that runs outside a request, as Grind jobs.
////
//// - `admit` keeps an inbound message, supersedes what the contact's earlier
////   messages started, and admits the message's trigger
////   (`decisions.admit`): it expects a registration by `recommend_within`
////   from now, within `tries` model tries, and admits a `clinic.register`
////   job, all in one transaction. A redelivered message admits nothing.
//// - `clinic.register` is one delivery (`decisions.work`): the record gives
////   the next try, the model runs outside any transaction, with a deadline
////   (`decisions_otp/isolated.try`), and the try is settled: the
////   recommendation, or the failed attempt (pointing at the provider
////   exchange when there was one). A failure with tries left snoozes the
////   job without counting it; the last try, or a failure another run
////   cannot change, gives up and ends the expectation. A newer message that
////   superseded the key in between, or the passing of `recommend_within`,
////   ends the expectation instead, and the job ends done.
//// - The settlement follower admits a `clinic.confirm` job for a released
////   registration, in the transaction that delivers the settlement notice.
//// - `clinic.confirm` sends Ana her confirmation under the release key and
////   reports the effect: performed, not performed, or uncertain until a
////   lookup by the key settles it.
////
//// Wake-ups (escalation and validity) are delivered by
//// `decisions_postgres.wake_worker`, registered by the composition root.

import clinic_registration/domain.{type Inbound, type Registration}
import clinic_registration/llm
import clinic_registration/messaging.{type Messaging}
import clinic_registration/store
import clinic_registration/telemetry
import decisions.{
  type Desk, type Expectation, type Key, type Ordinary, type Refusal, type Tries,
}
import decisions/ending
import decisions/key
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{NotPerformed, Performed, Ref, Uncertain}
import decisions_otp/isolated
import decisions_postgres
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import grind
import grind/abandoned
import grind/job
import grind/worker.{type Worker}
import http_gun
import pog
import sinal/correlation

/// The queue the clinic's own jobs run in.
pub const queue = "clinic"

/// Everything the jobs need, built by the composition root before the
/// runtime starts.
pub type Env {
  Env(
    jobs: grind.Grind,
    /// The pool the decision record's transactions start on.
    pool: decisions_postgres.Pool,
    desk: Desk(Registration, Ordinary, decisions_postgres.Tx),
    configuration: llm.Configuration,
    provider: llm.Provider,
    llm_client: http_gun.Client,
    messaging: Messaging,
    /// The wait before a failed model try is tried again.
    retry_after: Duration,
    /// How many model tries one message gets.
    tries: Tries,
    /// How long after its arrival a message may still be registered by the
    /// model. Past it the expectation lapses, whatever tries are left.
    recommend_within: Duration,
    /// The wait before an uncertain confirmation is looked up.
    reconcile_after: Duration,
    /// Runs after the model answered and before the recommendation's
    /// transaction. Production passes a function that does nothing; a test
    /// kills the worker here.
    after_model: fn(String) -> Nil,
  )
}

// -- Admission -------------------------------------------------------------------

/// Why the admission's transaction rolled back.
type Unadmitted {
  /// The channel delivered this message before.
  Redelivered
  /// A verb, the store or Grind failed, contention included.
  NotAdmitted(reason: String)
}

/// What `admit` did with a message.
pub type Admission {
  /// The message is new: it is kept, the contact's registrations not yet
  /// released (waiting, held, or still expected) are superseded (their ids
  /// are listed), its own registration is expected, and a registration job
  /// is admitted.
  Admitted(superseded: List(Key))
  /// The channel delivered this message before; nothing changed.
  Duplicate
}

/// The trigger. Safe to call again with the same message: the message's id
/// is its key, and the job's id is derived from it.
///
/// One transaction supersedes what the contact's earlier messages started
/// (`happened`), keeps the message, and admits its trigger (`admit`, after
/// `happened`, so a message does not supersede its own): the expectation
/// and the job. A model call for an older message that finishes later
/// settles on a key that ended `Superseded`, and nothing is recommended.
/// The library serialises admissions about one contact: `happened` takes
/// its lock on the contact first. Keeping the message after that lock
/// makes the message kept second the one admitted second, so its
/// conversation holds the first.
/// A redelivered message rolls the transaction back, supersession
/// included, and admits nothing.
pub fn admit(
  env: Env,
  message: Inbound,
  register: Worker(String, String, String),
) -> Result(Admission, String) {
  let not_admitted = fn(refusal) {
    decisions_postgres.Own(NotAdmitted(decisions.describe(refusal)))
  }
  let ran =
    decisions_postgres.transaction_with(env.pool, fn(tx) {
      use superseded <- result.try(
        decisions.happened(
          env.desk,
          tx,
          domain.newer_message,
          about: domain.subject(message.contact),
        )
        |> result.map_error(not_admitted),
      )
      use new <- result.try(
        store.insert_message(decisions_postgres.connection(tx), message)
        |> result.map_error(fn(error) {
          decisions_postgres.Own(NotAdmitted(store.describe(error)))
        }),
      )
      use Nil <- result.try(case new {
        True -> Ok(Nil)
        False -> Error(decisions_postgres.Own(Redelivered))
      })
      let key = domain.key(message.id)
      // The message is new, so is its key: `admit` expects it and admits
      // the job.
      use _standing <- result.try(
        decisions.admit(
          env.desk,
          tx,
          key:,
          expectation: expectation(env, message),
          enqueue: fn() {
            grind.submit_in(
              env.jobs,
              decisions_postgres.connection(tx),
              job.new(register, message.id)
                // Keys built from the channel's id are bounded
                // (`domain.bounded`), and so is the job's id.
                |> job.with_id("register:" <> domain.bounded(message.id))
                |> job.with_correlation(
                  correlation.from_key(decisions.key_to_string(key)),
                ),
            )
            |> result.replace(Nil)
          },
        )
        |> result.map_error(fn(error) {
          case error {
            decisions.AdmitRefused(refusal) -> not_admitted(refusal)
            decisions.EnqueueFailed(error) ->
              decisions_postgres.Own(
                NotAdmitted(grind.describe_submit_error(error)),
              )
          }
        }),
      )
      Ok(
        Admitted(list.append(
          list.map(superseded.expired, fn(known) { known.id }),
          superseded.not_begun,
        )),
      )
    })
  case ran {
    Ok(admission) -> Ok(admission)
    Error(decisions_postgres.OwnFailed(Redelivered)) -> Ok(Duplicate)
    // Nothing was kept: the channel delivers the message again.
    Error(decisions_postgres.OwnFailed(NotAdmitted(reason))) -> Error(reason)
    Error(decisions_postgres.LibraryFailed(failure)) ->
      Error(decisions_postgres.describe(failure))
  }
  |> result.map(fn(admission) {
    telemetry.emit(
      telemetry.admitted(),
      telemetry.Admitted(
        message: message.id,
        contact: message.contact,
        duplicate: admission == Duplicate,
      ),
    )
    admission
  })
}

/// What a message expects: a registration of its contact, by
/// `recommend_within` from its admission, within the message's tries.
pub fn expectation(env: Env, message: Inbound) -> Expectation {
  decisions.expectation(
    trigger: domain.trigger(message.id),
    about: domain.subject(message.contact),
    recommend_by: decisions.Within(env.recommend_within),
    tries: env.tries,
  )
}

// -- Registration ----------------------------------------------------------------

fn text_codec() -> worker.Codec(String) {
  worker.codec(worker.infallible(json.string), decode.string)
}

/// The registration worker: input is the message id. The message's key
/// ends with the job: a delivery that ends the job for good (its last
/// counted attempt, or discarded) abandons the key with the reason, and so
/// does Grind's settlement, in its own transaction, of a job whose lease
/// expiries used its replays up. The expectation ends now, and the message
/// leaves `GET /pending`, instead of waiting for `recommend_within`.
pub fn register_worker(env: Env) -> Worker(String, String, String) {
  worker.responding(
    "clinic.register",
    input: text_codec(),
    output: text_codec(),
    handle: fn(context, message_id) {
      register(env, worker.connection(context), message_id)
      |> ending_the_key(env, context, message_id, _)
    },
  )
  |> worker.with_queue(queue)
  |> worker.with_error_codec(text_codec())
  // A failed try snoozes the job; the expectation's tries end the key, so
  // the job's own attempts count only refusals worth backing off from. The
  // last try's failure ends the key instead of snoozing, and a message has
  // at most `max_tries`, so the job never reaches this limit, even for a
  // message admitted with more tries than are configured now.
  |> worker.with_max_snoozes(max_tries)
  |> worker.with_max_attempts(refusal_attempts)
  |> worker.with_retry_policy(fn(_, _) { worker.RetryAfter(env.retry_after) })
  // The handler is idempotent by its key: an attempt cut short is run again.
  |> worker.with_abandonment(worker.ReplayAfterLeaseExpiry(5))
  |> decisions_postgres.with_settlement(fn(tx, job) {
    let reason =
      "abandoned after "
      <> int.to_string(abandoned.replays(job))
      <> " replays: each delivery died with its node or outlived its lease"
    case abandon(env, tx, abandoned.input(job), reason) {
      Error(decisions.StoreFailed(_) as refusal) ->
        Error(decisions.describe(refusal))
      _ -> Ok(worker.ConfirmFailure(reason))
    }
  })
}

/// The register job's answer, with the message's key abandoned first when
/// the answer ends the job for good. Grind offers no transaction of its
/// own for a job that fails or is discarded, so an abandon the desk
/// refuses is added to the job's reason; a key still open then lapses at
/// `recommend_within`.
fn ending_the_key(
  env: Env,
  job: worker.Context,
  message_id: String,
  response: worker.Response(String, String),
) -> worker.Response(String, String) {
  let ended = fn(reason) {
    case
      decisions_postgres.refusing(env.pool, abandon(env, _, message_id, reason))
    {
      // A key never expected has nothing to end.
      Ok(Nil) | Error(decisions.NotExpected) -> reason
      Error(refusal) ->
        reason <> "; the key was not abandoned: " <> decisions.describe(refusal)
    }
  }
  case response {
    worker.Failed(reason) ->
      case worker.attempt(job) >= worker.max_attempts(job) {
        True -> worker.Failed(ended(reason))
        False -> response
      }
    worker.Discarded(reason) -> worker.Discarded(ended(reason))
    worker.Cancelled(reason) -> worker.Cancelled(ended(reason))
    worker.Succeeded(_) | worker.Snoozed(..) | worker.Uncertain(_) -> response
  }
}

/// Abandon the message's key, in `tx`, with why its register job ended. A
/// key no longer open is left as it is.
fn abandon(
  env: Env,
  tx: decisions_postgres.Tx,
  message_id: String,
  reason: String,
) -> Result(Nil, Refusal) {
  decisions.abandon(
    env.desk,
    tx,
    key: domain.key(message_id),
    reason: "the register job ended: " <> reason,
  )
  |> result.replace(Nil)
}

/// The most tries a message may have (`app.Config.tries`): the register
/// job's snooze limit.
pub const max_tries = 100

/// How many deliveries of the registration job a refusal that may pass
/// (contention, an unavailable store) gets.
const refusal_attempts = 5

/// One delivery of the registration job: the record says whether there
/// is a try to make and which, so a delivery after the recommendation or
/// after the expectation ended runs nothing; the model runs outside any
/// transaction, with a deadline. The try is taken and settled apart (what
/// `decisions.work` does) so that only the delivery whose try recommended
/// reports the recommendation, and a redelivery of a recommended key does
/// not report it again.
pub fn register(
  env: Env,
  db: pog.Connection,
  message_id: String,
) -> worker.Response(String, String) {
  case store.message(db, message_id) {
    Error(error) -> worker.Failed(store.describe(error))
    Ok(None) -> worker.Discarded("no message " <> message_id)
    Ok(Some(message)) -> {
      let in = fn(body) { decisions_postgres.refusing(env.pool, body) }
      case in(decisions.attempt(env.desk, _, key: domain.key(message_id))) {
        Ok(decisions.Open(taken)) -> {
          let outcome = try(env, db, message)(taken)
          let settled =
            in(decisions.settle(env.desk, _, attempt: taken, with: outcome))
          case settled, outcome {
            Ok(decisions.Recommended(known)), decisions.Recommend(_) ->
              telemetry.emit(
                telemetry.recommended(),
                telemetry.Recommended(
                  occurrence: decisions.key_to_string(known.id),
                  status: occurrence.status_name(known.status),
                  policy_version: option.unwrap(known.policy_version, 0),
                ),
              )
            // Reported once settled, so whether another try follows is
            // what the record says, under the tries the message was
            // admitted with.
            Ok(standing), decisions.Failed(failure)
            | Ok(standing), decisions.GaveUp(failure)
            ->
              telemetry.emit(
                telemetry.attempt_failed(),
                telemetry.AttemptFailed(
                  occurrence: decisions.key_to_string(decisions.attempt_key(
                    taken,
                  )),
                  failure: model.describe(failure.cause),
                  attempts: decisions.attempt_number(taken),
                  retry: case standing {
                    decisions.Open(_) -> True
                    decisions.Recommended(_) | decisions.Ended(_) -> False
                  },
                ),
              )
            _, _ -> Nil
          }
          registered(env, settled)
        }
        standing -> registered(env, standing)
      }
    }
  }
}

/// Where the key stands after a delivery, as the job's answer.
fn registered(
  env: Env,
  standing: Result(decisions.Standing(Registration), Refusal),
) -> worker.Response(String, String) {
  case standing {
    Ok(decisions.Recommended(known)) ->
      worker.Succeeded(occurrence.status_name(known.status))
    // Superseded by a newer message, lapsed, or given up: nothing is
    // left to try.
    Ok(decisions.Ended(cause)) ->
      worker.Succeeded("ended: " <> ending.describe(cause))
    // The try failed and the record holds its failure; the next is
    // open. Not counted against the job: the tries end the key.
    Ok(decisions.Open(next)) ->
      worker.Snoozed(
        after: env.retry_after,
        reason: "try "
          <> int.to_string(decisions.attempt_number(next))
          <> " is open",
      )
    Error(refusal) -> refused(refusal)
  }
}

/// A verb that failed in a transaction of its own, as the job's answer.
fn store_failed(
  failure: decisions_postgres.Failure,
) -> worker.Response(String, String) {
  case failure {
    decisions_postgres.Refused(refusal:) -> refused(refusal)
    _ -> worker.Failed(decisions_postgres.describe(failure))
  }
}

/// A refusal as the job's answer, as `decisions.handling` classifies it:
/// delivered again when it can help, ended otherwise.
fn refused(refusal: Refusal) -> worker.Response(String, String) {
  case decisions.handling(decisions.DeskRefused(refusal)) {
    decisions.Redeliver | decisions.Backoff ->
      worker.Failed(decisions.describe(refusal))
    decisions.SetAside | decisions.Drop ->
      worker.Discarded(decisions.describe(refusal))
  }
}

/// The heap the model's process may grow to before it is killed and its
/// call is a raise: the provider's answer and the prepared request.
fn model_heap() -> isolated.HeapLimit {
  let assert Ok(heap) = isolated.heap_limit(megabytes: 256)
  heap
}

/// One try of the model, `isolated.try` with the clinic's model. A
/// failure gives up at once when another run of the same call could not
/// answer differently; otherwise it uses one of the message's tries, and
/// the last ends them. `register` reports a failure once it is settled.
fn try(
  env: Env,
  db: pog.Connection,
  message: Inbound,
) -> fn(decisions.Attempt) -> decisions.Outcome(Registration) {
  let chosen =
    llm.live(env.configuration, env.provider, env.llm_client, llm.capture(db))
    |> isolated.model(
      within: duration.add(env.provider.deadline, duration.seconds(1)),
      heap: model_heap(),
    )
    |> after_answer(env.after_model, message.id)
  let tried =
    isolated.try(
      source: "clinic_registration",
      context: llm.manifest(message),
      sources: llm.sources(db),
      model: chosen,
    )
  fn(attempt) {
    case tried(attempt) {
      decisions.Failed(failure) ->
        case model.repeat_may_differ(failure.cause) {
          True -> decisions.Failed(failure)
          False -> decisions.GaveUp(failure)
        }
      outcome -> outcome
    }
  }
}

/// The model, followed by `hook` once it has answered.
fn after_answer(
  inner: model.Model(Registration),
  hook: fn(String) -> Nil,
  message_id: String,
) -> model.Model(Registration) {
  model.reporting(fn(context, sources) {
    let answered = model.run(inner, context, sources)
    hook(message_id)
    answered
  })
}

// -- The confirmation ------------------------------------------------------------

/// What the confirmation job sends, and under which key.
pub type Confirmation {
  Confirmation(occurrence: Key, key: String, phone: String, name: String)
}

fn confirmation_codec() -> worker.Codec(Confirmation) {
  worker.codec(
    worker.infallible(fn(c: Confirmation) {
      json.object([
        #("occurrence", json.string(decisions.key_to_string(c.occurrence))),
        #("key", json.string(c.key)),
        #("phone", json.string(c.phone)),
        #("name", json.string(c.name)),
      ])
    }),
    {
      use occurrence <- decode.field("occurrence", key.decoder())
      use key <- decode.field("key", decode.string)
      use phone <- decode.field("phone", decode.string)
      use name <- decode.field("name", decode.string)
      decode.success(Confirmation(occurrence:, key:, phone:, name:))
    },
  )
}

/// The confirmation worker.
pub fn confirm_worker(env: Env) -> Worker(Confirmation, String, String) {
  worker.responding(
    "clinic.confirm",
    input: confirmation_codec(),
    output: text_codec(),
    handle: fn(_context, confirmation) { confirm(env, confirmation) },
  )
  |> worker.with_queue(queue)
  |> worker.with_error_codec(text_codec())
  |> worker.with_max_attempts(10)
  |> worker.with_retry_policy(fn(_, _) {
    worker.RetryAfter(env.reconcile_after)
  })
  // A send is idempotent by its key, so an attempt cut short is run again.
  |> worker.with_abandonment(worker.ReplayAfterLeaseExpiry(5))
}

/// The text Ana receives.
pub fn confirmation_text(name: String) -> String {
  "Olá "
  <> first_name(name)
  <> ", your registration at Clínica X is complete. Reply with a day and time to book your appointment."
}

fn first_name(name: String) -> String {
  case string.split(string.trim(name), " ") {
    [first, ..] if first != "" -> first
    _ -> name
  }
}

/// One delivery of the confirmation job: look the message up by its key
/// first, so a send whose answer was lost is never repeated blindly.
pub fn confirm(
  env: Env,
  confirmation: Confirmation,
) -> worker.Response(String, String) {
  let report = fn(effect, done: worker.Response(String, String)) {
    case
      decisions_postgres.transaction(env.pool, decisions.report(
        env.desk,
        _,
        occurrence: confirmation.occurrence,
        effect:,
      ))
    {
      Ok(_) -> {
        telemetry.emit(
          telemetry.effect_reported(),
          telemetry.Reported(
            occurrence: decisions.key_to_string(confirmation.occurrence),
            effect: describe_effect(effect),
          ),
        )
        done
      }
      Error(failure) -> store_failed(failure)
    }
  }
  let performed = fn(receipt) {
    Performed(Ref(
      kind: "messaging.message",
      id: confirmation.key,
      revision: receipt,
    ))
  }
  case messaging.lookup(env.messaging, confirmation.key) {
    Error(reason) -> worker.Failed(reason)
    Ok(Some(receipt)) ->
      report(performed(receipt), worker.Succeeded("performed"))
    Ok(None) ->
      case
        messaging.send(
          env.messaging,
          key: confirmation.key,
          to: confirmation.phone,
          text: confirmation_text(confirmation.name),
        )
      {
        messaging.Delivered(receipt) ->
          report(performed(receipt), worker.Succeeded("performed"))
        messaging.Turned(reason) ->
          report(NotPerformed(reason), worker.Discarded(reason))
        messaging.Unreachable(reason) -> worker.Failed(reason)
        messaging.Unknown(reason) ->
          report(
            Uncertain(reason),
            worker.Snoozed(after: env.reconcile_after, reason:),
          )
      }
  }
}

/// An effect as one line.
pub fn describe_effect(effect: vocabulary.Effect) -> String {
  case effect {
    Performed(receipt:) -> "performed (" <> receipt.revision <> ")"
    NotPerformed(reason:) -> "not performed: " <> reason
    Uncertain(reason:) -> "uncertain: " <> reason
  }
}

/// What follows a settled registration: a released one gets a confirmation
/// job, admitted in the transaction that delivers the settlement notice. A
/// rejected, expired, withdrawn or refused one needs nothing here.
pub fn follower(
  env: Env,
  confirm: Worker(Confirmation, String, String),
) -> decisions_postgres.Follower {
  #(domain.point_name, fn(tx, id) {
    // A notice for a record that ended before it began reads as
    // `EndedBefore`; returned as the desk's refusal, the notice ends
    // delivered.
    use known <- result.try(
      decisions.read(env.desk, tx, occurrence: id)
      |> result.map_error(decisions.DeskRefused),
    )
    case occurrence.account(known) {
      occurrence.Done(final:, key:, ..) ->
        grind.submit_in(
          env.jobs,
          decisions_postgres.connection(tx),
          job.new(
            confirm,
            Confirmation(
              occurrence: id,
              key:,
              phone: known.subject.id,
              name: final.name,
            ),
          )
            |> job.with_id("confirm:" <> key)
            |> job.with_correlation(
              correlation.from_key(decisions.key_to_string(id)),
            ),
        )
        |> result.map_error(fn(error) {
          decisions.ApplicationFailed(grind.describe_submit_error(error))
        })
        |> result.replace(Nil)
      _ -> Ok(Nil)
    }
  })
}
