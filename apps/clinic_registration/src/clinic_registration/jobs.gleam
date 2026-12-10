//// The work that runs outside a request, as Grind jobs.
////
//// - `admit` keeps an inbound message, supersedes what the contact's earlier
////   messages started, and admits the message's trigger
////   (`decisions_postgres/trigger.submit`): it expects a registration by
////   `recommend_within` from now, within `tries` model tries, and admits
////   the register job, all in one transaction. A redelivered message
////   admits nothing.
//// - The register job is the point's trigger worker
////   (`decisions_postgres/trigger.worker`), one `decisions.work` per
////   delivery: the record gives the next try, the model runs outside any
////   transaction, with a deadline (`decisions_otp/isolated.try`), and the
////   try is settled: the recommendation, or the failed attempt (pointing at
////   the provider exchange when there was one). A failure with tries left
////   snoozes the job for `retry_after` without counting it; the last try,
////   or a failure another run cannot change, gives up and ends the
////   expectation. A newer message that superseded the key in between, or
////   the passing of `recommend_within`, ends the expectation instead, and
////   the job ends done. The trigger ends the key with the job.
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
import decisions/key
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{NotPerformed, Performed, Ref, Uncertain}
import decisions_otp/isolated
import decisions_postgres
import decisions_postgres/trigger.{type Submitted}
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import grind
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
    /// The wait before a failed model try is tried again, and before a
    /// register job's counted attempt is retried.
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
pub fn admit(env: Env, message: Inbound) -> Result(Admission, String) {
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
      // The message is new, so is its key: `submit` expects it and admits
      // the job.
      use _standing <- result.try(
        trigger.submit(
          triggers(env),
          tx,
          env.desk,
          key:,
          expectation: expectation(env, message),
          job: trigger.job(message.id)
            // Keys built from the channel's id are bounded
            // (`domain.bounded`), and so is the job's id.
            |> trigger.with_job_id("register:" <> domain.bounded(message.id))
            |> trigger.with_correlation(
              correlation.from_key(decisions.key_to_string(key)),
            ),
        )
        |> result.map_error(fn(refusal) {
          decisions_postgres.Own(NotAdmitted(trigger.describe_refusal(refusal)))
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

/// The most tries a message may have (`app.Config.tries`): the register
/// job's snooze limit.
pub const max_tries = 100

/// How many deliveries of the register job a counted failure (a refusal
/// worth backing off from, a try that raised) gets.
const refusal_attempts = 5

/// How many times a register delivery whose lease expired is replayed.
const lease_replays = 5

/// The register job's triggers, with the application's budgets: a failed
/// try is delivered again after `retry_after`, and a contended store after
/// the library's default 2 seconds (`with_redeliver_after` is not set),
/// neither counting an attempt; the job gets `refusal_attempts` counted
/// attempts, each retried after `retry_after`, and `lease_replays`
/// replays; and its snooze limit is `max_tries`, which failed tries and
/// contention share. Failed tries alone never reach it, even for a key
/// admitted with more tries than are configured now, but a store contended
/// long enough can reach it before the last try, and the key is then set
/// aside (abandoned) instead of given up. `admit` and `register_worker`
/// use the same.
pub fn triggers(env: Env) -> trigger.Triggers {
  let retry_after = env.retry_after
  trigger.new(env.jobs)
  |> trigger.with_queue(queue)
  |> trigger.with_attempts(refusal_attempts)
  |> trigger.with_snooze_limit(max_tries)
  |> trigger.with_backoff(fn(_failures) { retry_after })
  |> trigger.with_attempt_backoff(fn(_attempt) { retry_after })
  |> trigger.with_lease_replays(lease_replays)
}

/// The register worker, the point's trigger worker: each delivery is one
/// `decisions.work` of the message's key. The trigger ends the key with
/// the job: a job that ends for good (its last counted attempt, set aside,
/// or its lease replays used up, then in Grind's settlement transaction)
/// abandons the key with the reason, and the message leaves `GET
/// /pending` instead of waiting for `recommend_within`. A counted attempt
/// is retried after `retry_after`.
pub fn register_worker(env: Env) -> Worker(Submitted, String, String) {
  trigger.worker(
    triggers(env),
    desk: env.desk,
    try: fn(submitted) { try(env, submitted.payload) },
    observe: fn(context, _submitted, worked) {
      observe(worked, worker.snooze_count(context))
    },
  )
}

/// The application's events for what a delivery did: `recommended` from
/// the delivery that wrote the recommendation, and `attempt_failed` from
/// one whose try failed, once settled, with whether another try follows
/// (`retries`). Best-effort, as the trigger's observer is: an event may be
/// lost with its node, and a delivery that finds the key recommended emits
/// nothing.
fn observe(worked: decisions.Worked(Registration), snoozes: Int) -> Nil {
  case worked {
    decisions.Made(occurrence: known, ..) ->
      telemetry.emit(
        telemetry.recommended(),
        telemetry.Recommended(
          occurrence: decisions.key_to_string(known.id),
          status: occurrence.status_name(known.status),
          policy_version: option.unwrap(known.policy_version, 0),
        ),
      )
    decisions.Tried(attempt:, outcome: decisions.Failed(failure), standing:)
    | decisions.Tried(attempt:, outcome: decisions.GaveUp(failure), standing:) ->
      telemetry.emit(
        telemetry.attempt_failed(),
        telemetry.AttemptFailed(
          occurrence: decisions.key_to_string(decisions.attempt_key(attempt)),
          failure: model.describe(failure.cause),
          attempts: decisions.attempt_number(attempt),
          retry: retries(standing, snoozes:),
        ),
      )
    _ -> Nil
  }
}

/// Whether a delivery whose try failed is followed by another try: the
/// next try is open and the job, delivered again `snoozes` times so far,
/// has not reached its snooze limit. At the limit the trigger abandons the
/// key in this same delivery, so the open try never runs.
pub fn retries(standing: decisions.Standing(o), snoozes snoozes: Int) -> Bool {
  case standing {
    decisions.Open(_) -> snoozes < max_tries
    decisions.Recommended(_) | decisions.Ended(_) -> False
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

/// One try for the message under `message_id`. A message that is not kept
/// has nothing to register: the try abandons the key. One the store fails
/// to read is a failed try. Otherwise the model runs (`model_try`).
fn try(
  env: Env,
  message_id: String,
) -> fn(decisions.Attempt) -> decisions.Outcome(Registration) {
  let db = grind.connection(env.jobs)
  fn(attempt) {
    case store.message(db, message_id) {
      Ok(Some(message)) -> model_try(env, db, message)(attempt)
      Ok(None) -> decisions.Abandon("no message " <> message_id)
      Error(error) ->
        decisions.Failed(
          model.failure(model.ReadFailed(
            read: "message",
            argument: message_id,
            reason: store.describe(error),
          )),
        )
    }
  }
}

/// One try of the model, `isolated.try` with the clinic's model. A
/// failure gives up at once when another run of the same call could not
/// answer differently; otherwise it uses one of the message's tries, and
/// the last ends them. `observe` reports a failure once it is settled.
fn model_try(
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
