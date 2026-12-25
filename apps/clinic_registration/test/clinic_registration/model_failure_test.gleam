//// The model runs outside any transaction, with a deadline. A provider
//// failure, an undecodable answer or a missed deadline is a failed
//// attempt on the record, and the job tries again until the message's
//// tries give up; the card shows the attempts. A message that gave up or
//// lapsed leaves the operator's pending list. A worker killed after the
//// model answered and before the recommendation committed leaves nothing,
//// and the replayed job recommends once.

import clinic_registration/app
import clinic_registration/domain
import clinic_registration/evaluation
import clinic_registration/llm
import clinic_registration/scripted
import decisions
import decisions/ending.{DeadlinePassed, GaveUp}
import decisions/model
import decisions/occurrence.{type Pending, Pending}
import decisions_postgres
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/http
import gleam/list
import gleam/option.{Some}
import gleam/string
import gleam/time/duration
import support

fn failures(known: occurrence.Occurrence(a)) -> List(model.Cause) {
  list.map(known.attempts, fn(attempt) { attempt.failure.cause })
}

pub fn a_provider_failure_is_an_attempt_and_the_job_retries_test() {
  use env <- support.with_app(fn(config) { config })
  let phone = support.phone()
  scripted.script(env.services, phone, [
    scripted.Status(503),
    scripted.Answer(support.ana_answer(phone)),
  ])
  let message = support.message(phone, "Ana", support.ana_says)
  let known = support.arrive(env, message)

  let assert [model.ProviderFailed(..)] = failures(known)
  assert scripted.llm_calls(env.services, phone) == 2
  let #(_, card) = support.open(env, known.id, support.felipe)
  assert list.length(support.field(
      card,
      ["attempts"],
      decode.list(decode.string),
    ))
    == 1
}

pub fn an_undecodable_answer_is_an_attempt_with_its_exchange_kept_test() {
  use env <- support.with_app(fn(config) { config })
  let phone = support.phone()
  scripted.script(env.services, phone, [
    scripted.NotStructured("Acho que o nome dela é Ana."),
    scripted.Answer(support.ana_answer(phone)),
  ])
  let message = support.message(phone, "Ana", support.ana_says)
  let known = support.arrive(env, message)

  let assert [model.Undecodable(_)] = failures(known)
  // The failed attempt points at the exchange it could not read.
  let assert [attempt] = known.attempts
  let assert [exchange] = attempt.failure.evidence
  assert exchange.kind == llm.call_read
  // Both exchanges are evidence; only the second one is on the
  // recommendation.
  assert support.count(
      env,
      "SELECT count(*) FROM clinic_evidence WHERE kind = 'llm_wire.call'",
      [],
    )
    == 2
}

/// An answer that ends with a stop reason llm_wire does not know is not a
/// reading: it is an undecodable attempt, and the job tries again.
pub fn an_unrecognized_stop_is_an_attempt_test() {
  use env <- support.with_app(fn(config) { config })
  let phone = support.phone()
  scripted.script(env.services, phone, [
    scripted.UnrecognizedStop("pause_turn"),
    scripted.Answer(support.ana_answer(phone)),
  ])
  let message = support.message(phone, "Ana", support.ana_says)
  let known = support.arrive(env, message)

  let assert [model.Undecodable(reason)] = failures(known)
  assert reason
    == "the provider ended with an unrecognized stop reason: pause_turn"
  assert scripted.llm_calls(env.services, phone) == 2
}

pub fn a_missed_deadline_is_an_attempt_test() {
  use env <- support.with_app(fn(config) {
    app.Config(..config, model_deadline: duration.milliseconds(300))
  })
  let phone = support.phone()
  scripted.script(env.services, phone, [
    scripted.Stall(900, scripted.Answer(support.ana_answer(phone))),
    scripted.Answer(support.ana_answer(phone)),
  ])
  let message = support.message(phone, "Ana", support.ana_says)
  let known = support.arrive(env, message)
  let assert [model.Deadline(_)] = failures(known)
}

/// The record of a message that has not begun.
fn not_begun(env: support.Env, message_id: String) -> Result(Pending, Nil) {
  case
    decisions_postgres.transaction(env.app.pool, decisions.read_record(
      env.app.desk,
      _,
      key: domain.key(message_id),
    ))
  {
    Ok(decisions.NotBegun(pending)) -> Ok(pending)
    _ -> Error(Nil)
  }
}

pub fn every_try_failing_gives_up_with_the_attempts_on_the_record_test() {
  use env <- support.with_app(fn(config) { app.Config(..config, tries: 2) })
  let phone = support.phone()
  scripted.script(env.services, phone, [scripted.Status(503)])
  let message = support.message(phone, "Ana", support.ana_says)
  let assert Ok(_) = app.admit(env.app, message)

  // The second try was the last: its failure ends the expectation.
  assert support.eventually(8000, fn() {
    case not_begun(env, message.id) {
      Ok(Pending(ended: Some(GaveUp(_)), ..)) -> True
      _ -> False
    }
  })
  // No third attempt.
  process.sleep(800)
  let assert Ok(pending) = not_begun(env, message.id)
  assert list.length(pending.attempts) == 2
  let assert Some(GaveUp(failure)) = pending.ended
  let assert model.ProviderFailed(..) = failure.cause
  assert scripted.llm_calls(env.services, phone) == 2
  let assert Error(decisions.EndedBefore(GaveUp(_))) =
    support.read(env, message.id)
  let assert Ok(coverage) = evaluation.coverage(env.app.pool, env.app.desk)
  assert coverage.gave_up_before == 1
  // A message that gave up waits for nothing: the operator does not see it.
  assert listed(env) == []
  // Its card is gone, and the desk says how it ended.
  let opened =
    support.call(
      env,
      http.Post,
      support.card(domain.key(message.id), "open"),
      support.felipe,
      "",
    )
  assert opened.status == 410
  assert support.field(opened.body, ["error"], decode.string) == "given_up"
}

/// A card route whose id is too long to be a key names no card, for a
/// signed-in validator too.
pub fn a_card_id_too_long_for_a_key_is_unknown_test() {
  use env <- support.with_app(fn(config) { config })
  let answer =
    support.call(
      env,
      http.Post,
      "/cards/" <> string.repeat("k", 300) <> "/open",
      support.felipe,
      "",
    )
  assert answer.status == 404
  assert support.field(answer.body, ["error"], decode.string) == "unknown_card"
}

pub fn a_worker_killed_after_the_model_answered_recommends_once_test() {
  let key = support.tag("kill-after-model-")
  use env <- support.with_app(fn(config) {
    app.Config(..config, after_model: fn(_) {
      case support.once(key) {
        True -> process.kill(process.self())
        False -> Nil
      }
    })
  })
  let phone = support.phone()
  scripted.script(env.services, phone, [
    scripted.Answer(support.ana_answer(phone)),
  ])
  let message = support.message(phone, "Ana", support.ana_says)
  let assert Ok(_) = app.admit(env.app, message)

  // The first attempt dies before its transaction: nothing is on the
  // record. Grind replays it once its lease expires.
  assert support.eventually(1500, fn() {
    scripted.llm_calls(env.services, phone) == 1
  })
  assert support.status_of(env, message.id) == "absent"
  assert support.eventually(15_000, fn() {
    support.status_of(env, message.id) == "awaiting"
  })
  let assert Ok(known) = support.read(env, message.id)
  assert known.attempts == []
  assert scripted.llm_calls(env.services, phone) == 2
  assert support.registrations(env) == 1
}

pub fn an_operator_sees_the_messages_still_waiting_for_a_recommendation_test() {
  // The first try fails, and the second waits long after the test.
  use env <- support.with_app(fn(config) {
    app.Config(..config, tries: 2, retry_after: duration.minutes(5))
  })
  let phone = support.phone()
  scripted.script(env.services, phone, [scripted.Status(503)])
  let message = support.message(phone, "Ana", support.ana_says)
  let assert Ok(_) = app.admit(env.app, message)
  assert support.eventually(5000, fn() {
    case support.read(env, message.id) {
      Error(decisions.NotRecommended(attempts: [_])) -> True
      _ -> False
    }
  })

  // The model failed with a try left: the message is still expected,
  // since it arrived, until its expectation lapses.
  let pending =
    support.call(env, http.Get, "/pending", support.felipe, "").body
    |> support.field(
      ["pending"],
      decode.list({
        use occurrence <- decode.field("occurrence", decode.string)
        use since <- decode.field("since", decode.int)
        use due <- decode.field("due", decode.int)
        decode.success(#(occurrence, since, due))
      }),
    )
  let assert [#(occurrence, since, due)] = pending
  assert occurrence == decisions.key_to_string(domain.key(message.id))
  assert since > 0
  assert due > since
  let assert Ok(coverage) = evaluation.coverage(env.app.pool, env.app.desk)
  assert coverage.still_expected == 1
}

/// The messages `GET /pending` lists, by occurrence.
fn listed(env: support.Env) -> List(String) {
  support.call(env, http.Get, "/pending", support.felipe, "").body
  |> support.field(
    ["pending"],
    decode.list(decode.field("occurrence", decode.string, decode.success)),
  )
}

/// A message whose model failed with a try left, and whose next try waits
/// past its `recommend_within`, lapses: its wake-up ends the expectation at
/// the deadline, and the operator no longer sees it waiting.
pub fn a_message_that_lapses_leaves_the_pending_list_test() {
  use env <- support.with_app(fn(config) {
    app.Config(
      ..config,
      tries: 2,
      retry_after: duration.minutes(5),
      recommend_within: duration.seconds(2),
    )
  })
  let phone = support.phone()
  scripted.script(env.services, phone, [scripted.Status(503)])
  let message = support.message(phone, "Ana", support.ana_says)
  let assert Ok(_) = app.admit(env.app, message)
  let occurrence = decisions.key_to_string(domain.key(message.id))
  assert support.eventually(5000, fn() { listed(env) == [occurrence] })

  assert support.eventually(15_000, fn() { listed(env) == [] })
  let assert Ok(pending) = not_begun(env, message.id)
  assert pending.ended == Some(DeadlinePassed)
  assert list.length(pending.attempts) == 1
}
