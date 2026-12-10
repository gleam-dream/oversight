//// The models and the worker that runs them. A post goes through a
//// cascade: a cheap rule model answers the obvious cases and abstains on
//// the rest, and a slower classifier answers what remains, reading the
//// author's history and the thread through captured reads. In production
//// each model runs in a process of its own with a deadline
//// (`decisions_otp/isolated`); under replay the same models run as plain
//// functions over the record.

import decisions.{type Desk, type HandlerFailure, type Ordinary}
import decisions/fact
import decisions/model.{type Failure, type Model, type Sources, Sources}
import decisions/occurrence.{type Occurrence}
import decisions/vocabulary.{
  type Manifest, type Trigger, Classifier, Manifest, Recommendation, RuleFired,
  Rules, Trigger,
}
import decisions_otp/backlog.{type Submitted}
import decisions_otp/isolated
import decisions_otp/runtime.{type Delivered}
import decisions_otp/store.{type Store, type Tx}
import gleam/erlang/process
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import json/blueprint/codec.{type Codec}
import moderation_desk/domain.{
  type Action, type Author, type Post, type Thread, Breaks, Clean, Hide, Publish,
  Spam,
}
import moderation_desk/point
import moderation_desk/scripted.{type Fault}
import moderation_desk/telemetry
import moderation_desk/wiring
import sinal

/// What the classifier reads: the post, its author's history and its
/// thread.
pub type PostContext {
  PostContext(post: Post, author: Author, thread: Thread)
}

/// How long each model may take, and how long the scripted classifier
/// takes when nothing goes wrong.
pub type Timing {
  Timing(
    rules_within: Duration,
    classifier_within: Duration,
    classifier_ms: Int,
  )
}

fn decoded(
  codec: Codec(a),
  text: String,
  read: String,
  argument: String,
) -> Result(a, Failure) {
  domain.from_text(codec, text)
  |> result.map_error(fn(reason) {
    model.failure(model.ReadFailed(read:, argument:, reason:))
  })
}

/// The post the context names.
pub fn post_of(context: Manifest, sources: Sources) -> Result(Post, Failure) {
  case context.refs {
    [ref, ..] if ref.kind == "post" -> {
      use text <- result.try(sources.resolve(ref))
      decoded(domain.post_codec(), text, "post", ref.id)
    }
    _ -> Error(model.failure(model.NotRecorded(read: "post", argument: "")))
  }
}

/// The classifier's reader. The same function serves the model, the
/// card (`decisions/view.context`) and a replay, so all three receive the
/// same value.
pub fn reader() -> model.Reader(PostContext) {
  fn(context: Manifest, sources: Sources) {
    use post <- result.try(post_of(context, sources))
    use history <- result.try(sources.read(wiring.author_history, post.author))
    use author <- result.try(decoded(
      domain.author_codec(),
      history,
      wiring.author_history,
      post.author,
    ))
    use found <- result.try(sources.read(wiring.thread_read, post.thread))
    use thread <- result.try(decoded(
      domain.thread_codec(),
      found,
      wiring.thread_read,
      post.thread,
    ))
    Ok(PostContext(post:, author:, thread:))
  }
}

/// What the rule model answers for a text, with the rule that fired, or
/// `None` when no rule applies.
pub fn rule_answer(text: String) -> Option(#(Action, domain.Category, String)) {
  case
    string.contains(text, "http://cheap-pills."),
    string.starts_with(text, "thanks!") && string.length(text) <= 20
  {
    True, _ -> Some(#(Hide(Spam), Breaks(Spam), "known-spam-domain"))
    False, True -> Some(#(Publish, Clean, "short-thanks"))
    False, False -> None
  }
}

/// The rule model. It reads nothing beyond the post and declines when no
/// rule applies, which makes a cascade ask the next stage.
pub fn rules() -> Model(Action) {
  model.new(fn(context, sources) {
    use post <- result.try(post_of(context, sources))
    case rule_answer(post.text) {
      Some(#(action, category, rule)) ->
        Ok(Recommendation(
          output: action,
          by: Rules(name: "moderation-rules", version: "1"),
          explanation: RuleFired(rule),
          signals: [
            fact.set(point.stage(), "rules"),
            fact.set(point.category(), domain.category_name(category)),
            fact.set(point.confidence(), 1.0),
          ],
          reads: vocabulary.no_reads,
        ))
      None -> Error(model.failure(model.Declined("no rule applies")))
    }
  })
}

/// The scripted classifier of `version`, suffering `fault`, taking
/// `latency_ms` when healthy. Its reads are observed: every read the
/// reader made is on the recommendation.
pub fn classifier(
  version: String,
  fault: Fault,
  latency_ms: Int,
) -> Model(Action) {
  model.over(reader(), fn(context: PostContext) {
    case fault {
      scripted.Hangs -> process.sleep_forever()
      scripted.Raises -> panic as "the classifier crashed"
      scripted.Slow(ms) -> process.sleep(ms)
      scripted.Healthy -> process.sleep(latency_ms)
    }
    let answer =
      scripted.classify(version, context.post, context.author, context.thread)
    Ok(Recommendation(
      output: answer.action,
      by: Classifier(name: "moderation-classifier", version:),
      explanation: RuleFired(
        "scripted:" <> domain.category_name(answer.category),
      ),
      signals: [
        fact.set(point.stage(), "classifier"),
        fact.set(point.confidence(), answer.confidence),
        fact.set(point.category(), domain.category_name(answer.category)),
        fact.set(point.new_author(), domain.is_new(context.author)),
      ],
      reads: vocabulary.no_reads,
    ))
  })
}

/// The production cascade: each model in a process of its own with its
/// deadline.
pub fn cascade(version: String, fault: Fault, timing: Timing) -> Model(Action) {
  model.cascade([
    isolated.model(rules(), within: timing.rules_within, heap: model_heap()),
    isolated.model(
      classifier(version, fault, timing.classifier_ms),
      within: timing.classifier_within,
      heap: model_heap(),
    ),
  ])
}

/// The heap a model's process may grow to before it is killed and its
/// call is a raise. The scripted models hold one post and its context.
fn model_heap() -> isolated.HeapLimit {
  let assert Ok(heap) = isolated.heap_limit(megabytes: 64)
  heap
}

/// The cascade as a pure candidate for a replay: no process, no deadline,
/// no latency.
pub fn candidate(version: String) -> Model(Action) {
  model.cascade([
    rules(),
    classifier(version, scripted.Healthy, 0),
  ])
}

/// What a model may read in production. A post resolves to its revision;
/// a read is captured as evidence before the model sees it, so the card
/// and a replay get the same content later.
pub fn sources(s: Store) -> Sources {
  Sources(resolve: wiring.content(s), read: fn(name, argument) {
    store.transaction(s, fn(tx) {
      model.capture(store.evidence(), tx, name:, argument:, fetch: fn() {
        wiring.read_body(tx, name, argument)
        |> result.replace_error("nothing to read")
      })
    })
    |> result.map_error(fn(reason) {
      model.failure(model.ReadFailed(read: name, argument:, reason:))
    })
  })
}

// -- The worker ------------------------------------------------------------------------

/// Everything a worker needs.
pub type Env {
  Env(
    store: Store,
    desk: Desk(Action, Ordinary, Tx),
    /// Who the application is, as its telemetry events say.
    source: String,
    timing: Timing,
    /// The fault the classifier suffers for a post on a try, numbered
    /// from 1.
    faults: fn(Post, Int) -> Fault,
  )
}

/// What asked for the decision about a key: the post revision it names.
pub fn trigger(key: decisions.Key) -> Trigger {
  Trigger(kind: "post", id: decisions.key_to_string(key))
}

/// The payload of a trigger: the post's key, which names its revision.
pub fn payload(key: decisions.Key) -> String {
  decisions.key_to_string(key)
}

/// What admitting a revision expects: a recommendation for its key while
/// an occurrence about it could still be decided, within the point's
/// tries.
pub fn expectation(key: decisions.Key, post: Post) -> decisions.Expectation {
  decisions.expectation(
    trigger: trigger(key),
    about: wiring.subject(post.id),
    recommend_by: decisions.Within(duration.minutes(point.valid_minutes)),
    tries: point.tries(),
  )
}

/// How a trigger becomes a recommendation, for `decisions_otp/runtime`:
/// `decisions.work` takes the key's try, runs the cascade on it and
/// settles what it answered. A key already recommended or ended is done
/// without running a model; one superseded by an edit is ended, and the
/// edit's own trigger decides. A failed model is a failed try on the
/// record: the runtime delivers the trigger again after a backoff, and
/// the last of the point's tries gives the key up.
pub fn work(env: Env) -> fn(Submitted) -> Result(Delivered, HandlerFailure) {
  fn(submitted: Submitted) {
    // The try reports here whether it recommended, so a fresh
    // recommendation is reported once and a redelivery of a recommended
    // key is not.
    let tried = process.new_subject()
    let worked =
      decisions.work(
        env.desk,
        in: store.transaction(env.store, _),
        key: submitted.key,
        try: fn(attempt) {
          let outcome = try(env, submitted, attempt)
          process.send(tried, outcome)
          outcome
        },
      )
    case worked, process.receive(tried, 0) {
      Ok(decisions.Recommended(occurrence)), Ok(decisions.Recommend(_)) ->
        report(env.source, occurrence)
      _, _ -> Nil
    }
    runtime.handled(worked)
  }
}

/// One try of the cascade on the revision the trigger names. The
/// classifier's fault is chosen by the try's number, so a fault that
/// strikes once strikes only the first. A payload that names no revision
/// in the store has nothing to classify: the try abandons the key.
fn try(
  env: Env,
  submitted: Submitted,
  attempt: decisions.Attempt,
) -> decisions.Outcome(Action) {
  case wiring.reading(env.store, post_in(_, submitted.payload)) {
    Error(reason) -> decisions.Abandon(reason)
    Ok(post) -> {
      let model =
        cascade(
          wiring.reading(env.store, wiring.classifier_version),
          env.faults(post, decisions.attempt_number(attempt)),
          env.timing,
        )
      isolated.try(
        source: env.source,
        context: Manifest(
          refs: [wiring.post_ref(post)],
          renderer: wiring.renderer,
        ),
        sources: sources(env.store),
        model:,
      )(attempt)
    }
  }
}

fn post_in(tx: Tx, payload: String) -> Result(Post, String) {
  case string.split_once(payload, "@") {
    Ok(#(prefixed, revision)) -> {
      let id = string.replace(prefixed, point.name <> ":", "")
      wiring.revision(tx, id, revision)
      |> result.replace_error("no revision " <> payload)
    }
    Error(Nil) -> Error("a trigger payload names no revision: " <> payload)
  }
}

/// Emit what the policy said about a fresh recommendation.
fn report(source: String, occurrence: Occurrence(Action)) -> Nil {
  let signals = occurrence.recommendation.signals
  sinal.emit(
    telemetry.post_recommended(),
    telemetry.Count(1),
    telemetry.Recommended(
      source:,
      occurrence: decisions.key_to_string(occurrence.id),
      stage: fact.get(signals, point.stage()) |> result.unwrap("unknown"),
      outcome: case occurrence.status {
        occurrence.Awaiting(_) | occurrence.Recommended(_) -> telemetry.Waiting
        _ -> telemetry.Proceeded
      },
      sampled: occurrence.sampled,
    ),
  )
}
