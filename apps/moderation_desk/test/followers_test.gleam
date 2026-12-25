//// What follows a settlement, time as a fact, edits and appeals.

import decisions
import decisions/ending.{Abandoned, DeadlinePassed, GaveUp, Superseded}
import decisions/fact
import decisions/model
import decisions/occurrence
import decisions/vocabulary.{
  Approve, Assessment, Manifest, Reason, Recommendation, Reject, RuleFired,
  Rules, Wrong,
}
import decisions_otp/runtime
import decisions_otp/store
import gleam/erlang/process
import gleam/list
import gleam/option.{None, Some}
import gleam/order
import gleam/string
import gleam/time/duration
import moderation_desk/app
import moderation_desk/desk.{Moderating, Person}
import moderation_desk/domain
import moderation_desk/followers
import moderation_desk/intake
import moderation_desk/models
import moderation_desk/point
import moderation_desk/scripted
import moderation_desk/wiring
import support

fn nobody() -> app.Config {
  support.with_people([
    Person(
      validator: desk.moderator("ana"),
      role: Moderating,
      think_ms: 0,
      poll_ms: 20,
      on_duty: False,
    ),
  ])
}

/// Each released action reaches the platform once: the visibility, a
/// strike for a hide, a safety case for an escalation, one notification.
pub fn a_release_publishes_hides_or_escalates_once_test() {
  let a = support.start(app.config())
  let ordinary = scripted.post(50)
  let spam = scripted.post(1)
  let threat = scripted.post(97)
  let posts = [ordinary, spam, threat]
  support.receive_all(a, posts)
  support.settle(a, posts, within: 10_000)
  assert support.visibility(a, ordinary) == Ok(domain.Published)
  assert support.visibility(a, spam) == Ok(domain.Hidden(domain.Spam))
  assert support.visibility(a, threat)
    == Ok(domain.WithSafetyTeam("threat of violence"))
  let assert Ok(author) = support.reading(a, wiring.author(_, spam.author))
  assert author.strikes == 1
  assert support.reading(a, store.get(_, wiring.safety, threat.id))
    == Ok("threat of violence")
  assert list.sort(support.notified(a), fn(x, y) { compare(x.0, y.0) })
    == list.sort(list.map(posts, fn(p) { #(support.key(p), 1) }), fn(x, y) {
      compare(x.0, y.0)
    })
  app.stop(a)
}

fn compare(a: decisions.Key, b: decisions.Key) -> order.Order {
  string.compare(decisions.key_to_string(a), decisions.key_to_string(b))
}

/// Nobody is on duty. After 30 minutes the occurrence waits for seniors;
/// when its validity passes it expires, and the application hides the
/// post until someone looks again.
pub fn an_undecided_post_escalates_then_expires_test() {
  let a = support.start(nobody())
  let s = app.store_of(a)
  let insult = scripted.post(88)
  support.receive_all(a, [insult])
  let assert True =
    app.wait_until(
      fn() { support.awaiting(a, insult) == [point.moderators] },
      within: 5000,
    )
  store.advance(s, duration.minutes(31))
  let assert True =
    app.wait_until(
      fn() { support.awaiting(a, insult) == [point.seniors] },
      within: 5000,
    )
  store.advance(s, duration.minutes(90))
  support.settle(a, [insult], within: 5000)
  let known = support.occurrence(a, insult)
  assert known.status == occurrence.Expired(DeadlinePassed)
  assert support.visibility(a, insult)
    == Ok(domain.HiddenPendingReview(domain.NobodyDecided))
  let assert [#(_, _, domain.YourPostAwaitsReview)] =
    support.reading(a, wiring.notifications)
  app.stop(a)
}

/// A paused runtime delivers nothing while time passes. Stopping its
/// whole tree loses only a delivery in hand, which rolls back: the
/// escalations are rows, and the runtime the root starts again over the
/// same store delivers them.
pub fn escalations_survive_a_runtime_stopped_and_started_again_test() {
  let a = support.start(nobody())
  let s = app.store_of(a)
  let posts = [scripted.post(88), scripted.post(89), scripted.post(90)]
  support.receive_all(a, posts)
  let assert True =
    app.wait_until(
      fn() {
        list.all(posts, fn(p) { support.awaiting(a, p) == [point.moderators] })
      },
      within: 5000,
    )
  let control = app.control(a)
  let assert Ok(before) = runtime.supervisor_of(control)
  let assert Ok(Nil) = app.pause_runtime(a)
  store.advance(s, duration.minutes(31))
  process.sleep(100)
  assert list.all(posts, fn(p) { support.awaiting(a, p) == [point.moderators] })
  assert list.length(store.wakes(app.store_of(a))) == 6
  let assert Ok(Nil) = app.restart_runtime(a)
  let assert True =
    app.wait_until(
      fn() {
        list.all(posts, fn(p) { support.awaiting(a, p) == [point.seniors] })
      },
      within: 5000,
    )
  let assert Ok(after) = runtime.supervisor_of(control)
  assert before != after
  support.check(a)
  app.stop(a)
}

/// Under version 2 a hide for abuse waits for two moderators, and after
/// 30 minutes for a senior. The escalation asks for a senior's approval:
/// one moderator's approval standing does not meet it, so the occurrence
/// goes on waiting, now for seniors; one senior's approval standing
/// already meets it, so the escalation accepts and releases the hide.
pub fn the_escalation_accepts_only_what_the_standing_approvals_meet_test() {
  let a = support.start(nobody())
  support.publish_version_2(a)
  let s = app.store_of(a)
  // Posts 88 and 89 are insults by established authors.
  let first = scripted.post(88)
  let second = scripted.post(89)
  support.receive_all(a, [first, second])
  let assert True =
    app.wait_until(
      fn() {
        support.awaiting(a, first) == [point.moderators]
        && support.awaiting(a, second) == [point.moderators]
      },
      within: 5000,
    )
  let assert Ok(decisions.VerdictStands(_)) =
    desk.decide_now(
      s,
      app.desk_of(a),
      desk.moderator("bia"),
      support.key(first),
      Approve,
    )
  let assert Ok(decisions.VerdictStands(_)) =
    desk.decide_now(
      s,
      app.desk_of(a),
      desk.senior("carla"),
      support.key(second),
      Approve,
    )
  assert support.awaiting(a, first) == [point.moderators]
  assert support.awaiting(a, second) == [point.moderators]
  store.advance(s, duration.minutes(31))
  support.settle(a, [second], within: 5000)
  assert support.visibility(a, second) == Ok(domain.Hidden(domain.Abuse))
  let assert True =
    app.wait_until(
      fn() { support.awaiting(a, first) == [point.seniors] },
      within: 5000,
    )
  assert support.visibility(a, first) == Ok(domain.Pending)
  support.check(a)
  app.stop(a)
}

/// An edit supersedes the waiting recommendation about the old text; the
/// old one tells nobody, and the new revision is decided on its own.
pub fn an_edit_supersedes_a_waiting_recommendation_test() {
  let a = support.start(nobody())
  support.publish_version_2(a)
  let s = app.store_of(a)
  // Post 91 is an insult by an established author.
  let insult = scripted.post(91)
  support.receive_all(a, [insult])
  let assert True =
    app.wait_until(fn() { support.awaiting(a, insult) != [] }, within: 5000)
  let assert Ok(edited) =
    intake.edit(s, app.desk_of(a), insult.id, "thanks for the patch, it works")
  assert edited.superseded == 1
  assert edited.post.revision == 2
  support.settle(a, [edited.post], within: 5000)
  let assert Ok(old) =
    store.transaction(app.store_of(a), decisions.read(
      app.desk_of(a),
      _,
      occurrence: support.key(insult),
    ))
  assert old.status == occurrence.Expired(Superseded(point.edited))
  assert support.visibility(a, insult) == Ok(domain.Published)
  // One notification, about the new revision.
  assert support.notified(a) == [#(support.key(edited.post), 1)]
  support.check(a)
  app.stop(a)
}

/// An appeal is a later assessment on the released occurrence. Upheld,
/// it publishes the post and takes the strike back; the verdict and the
/// output stay as they were.
pub fn an_upheld_appeal_is_an_assessment_and_publishes_the_post_test() {
  let a = support.start(app.config())
  let s = app.store_of(a)
  let insult = scripted.post(91)
  support.receive_all(a, [insult])
  support.settle(a, [insult], within: 5000)
  assert support.visibility(a, insult) == Ok(domain.Hidden(domain.Abuse))
  let before = support.occurrence(a, insult)
  let assert Ok(Nil) =
    intake.appeal(s, app.desk_of(a), insult.id, intake.Upheld)
  let after = support.occurrence(a, insult)
  assert after.status == before.status
  assert occurrence.verdicts(after) == occurrence.verdicts(before)
  let assert [Assessment(finding: Wrong(Some(domain.Publish)), ..)] =
    occurrence.assessments(after)
  assert support.visibility(a, insult) == Ok(domain.Published)
  let assert Ok(author) = support.reading(a, wiring.author(_, insult.author))
  assert author.strikes == 0
  // A post still waiting has nothing to appeal.
  let waiting = scripted.post(92)
  app.stop(a)
  let b = support.start(nobody())
  support.receive_all(b, [waiting])
  let assert True =
    app.wait_until(fn() { support.awaiting(b, waiting) != [] }, within: 5000)
  let assert Error(_) =
    intake.appeal(app.store_of(b), app.desk_of(b), waiting.id, intake.Upheld)
  app.stop(b)
}

/// A moderator who rejects the recommendation releases nothing: the post
/// is hidden until someone looks again.
pub fn a_rejection_hides_the_post_pending_review_test() {
  let a = support.start(nobody())
  let post = scripted.post(50)
  support.receive_all(a, [post])
  let assert True =
    app.wait_until(fn() { support.awaiting(a, post) != [] }, within: 5000)
  let assert Ok(decisions.VerdictStands(_)) =
    desk.decide_now(
      app.store_of(a),
      app.desk_of(a),
      desk.moderator("bia"),
      support.key(post),
      Reject(Reason("unclear", None)),
    )
  support.settle(a, [post], within: 5000)
  assert support.visibility(a, post)
    == Ok(domain.HiddenPendingReview(domain.ModeratorRejected))
  app.stop(a)
}

/// Version 2 holds a confident hide of spam for its undo window. A
/// moderator may not take it back; a senior may, and the post is shown.
pub fn a_senior_takes_back_a_held_hide_test() {
  let a = support.start(nobody())
  support.publish_version_2(a)
  let s = app.store_of(a)
  // Post 81 is crypto spam by an established author.
  let spam = scripted.post(81)
  support.receive_all(a, [spam])
  let assert True =
    app.wait_until(fn() { app.all_settled_or_held(a, [spam]) }, within: 5000)
  let key = support.key(spam)
  let assert occurrence.Held(final: domain.Hide(domain.Spam), ..) =
    support.occurrence(a, spam).status
  let assert Error(_) =
    store.transaction(s, fn(tx) {
      decisions.withdraw_as(
        app.desk_of(a),
        tx,
        occurrence: key,
        by: desk.moderator("bia"),
      )
    })
  let assert Ok(_) =
    store.transaction(s, fn(tx) {
      decisions.withdraw_as(
        app.desk_of(a),
        tx,
        occurrence: key,
        by: desk.senior("carla"),
      )
    })
  support.settle(a, [spam], within: 5000)
  assert support.occurrence(a, spam).status == occurrence.Withdrawn("carla")
  assert support.visibility(a, spam) == Ok(domain.Published)
  assert support.reading(a, store.count(_, wiring.released)) == 0
  let assert [#(_, _, domain.YourPostIsLive)] =
    support.reading(a, wiring.notifications)
  support.check(a)
  app.stop(a)
}

/// An edit during the undo window supersedes the held hide: nothing is
/// released for the old text, and the new revision is decided on its own.
pub fn an_edit_during_the_hold_supersedes_the_held_hide_test() {
  let a = support.start(nobody())
  support.publish_version_2(a)
  let s = app.store_of(a)
  let spam = scripted.post(82)
  support.receive_all(a, [spam])
  let assert True =
    app.wait_until(fn() { app.all_settled_or_held(a, [spam]) }, within: 5000)
  let assert Ok(edited) =
    intake.edit(s, app.desk_of(a), spam.id, "thanks for the patch, it works")
  assert edited.superseded == 1
  support.settle(a, [edited.post], within: 5000)
  // Past the old hold's end: its wake-up was cancelled.
  store.advance(s, duration.minutes(point.undo_minutes + 1))
  process.sleep(50)
  let assert Ok(old) =
    store.transaction(app.store_of(a), decisions.read(
      app.desk_of(a),
      _,
      occurrence: support.key(spam),
    ))
  assert old.status == occurrence.Expired(Superseded(point.edited))
  assert support.visibility(a, spam) == Ok(domain.Published)
  // One release: the new revision's publish.
  assert support.reading(a, store.count(_, wiring.released)) == 1
  assert support.notified(a) == [#(support.key(edited.post), 1)]
  support.check(a)
  app.stop(a)
}

/// Record a recommendation for `post` after its expectation was ended by
/// `end`, and read back the occurrence it began.
fn recommended_late(
  a: app.App,
  post: domain.Post,
  within: duration.Duration,
  end: fn(decisions.Key, decisions.Attempt) -> Nil,
) -> occurrence.Occurrence(domain.Action) {
  let key = support.key(post)
  let assert Ok(decisions.Open(attempt)) =
    store.transaction(app.store_of(a), decisions.expect(
      app.desk_of(a),
      _,
      key:,
      expectation: decisions.expectation(
        trigger: models.trigger(key),
        about: wiring.subject(post.id),
        recommend_by: decisions.Within(within),
        tries: point.tries(),
      ),
    ))
  end(key, attempt)
  let proposal =
    decisions.proposal(
      context: Manifest(
        refs: [wiring.post_ref(post)],
        renderer: wiring.renderer,
      ),
      recommending: Recommendation(
        output: domain.Publish,
        by: Rules(name: "moderation-rules", version: "1"),
        explanation: RuleFired("short-thanks"),
        signals: [
          fact.set(point.stage(), "rules"),
          fact.set(point.category(), "clean"),
          fact.set(point.confidence(), 1.0),
        ],
        reads: vocabulary.no_reads,
      ),
    )
  let assert Ok(decisions.Recommended(known)) =
    store.transaction(app.store_of(a), decisions.settle(
      app.desk_of(a),
      _,
      attempt:,
      with: decisions.Recommend(proposal),
    ))
  known
}

/// A recommendation recorded after its expectation was abandoned, given up
/// or lapsed begins expired with that ending, and nobody is asked about
/// it. The platform reads each as superseded: the post waits for its next
/// revision, as it does after a give-up before any recommendation.
pub fn a_recommendation_after_its_expectation_ended_is_superseded_test() {
  let a = support.start(nobody())
  let in_an_hour = duration.minutes(60)

  let abandoned =
    recommended_late(a, scripted.post(9001), in_an_hour, fn(key, _) {
      let assert Ok(_) =
        store.transaction(app.store_of(a), decisions.abandon(
          app.desk_of(a),
          _,
          key:,
          reason: "the revision is gone",
        ))
      Nil
    })
  let assert occurrence.Expired(cause: Abandoned(_)) = abandoned.status
  assert followers.settlement(abandoned) == Ok(domain.Superseded)

  let given_up =
    recommended_late(a, scripted.post(9002), in_an_hour, fn(_, attempt) {
      let assert Ok(_) =
        store.transaction(app.store_of(a), decisions.settle(
          app.desk_of(a),
          _,
          attempt:,
          with: decisions.GaveUp(model.failure(model.Declined("broken"))),
        ))
      Nil
    })
  let assert occurrence.Expired(cause: GaveUp(_)) = given_up.status
  assert followers.settlement(given_up) == Ok(domain.Superseded)

  let lapsed =
    recommended_late(
      a,
      scripted.post(9003),
      duration.milliseconds(50),
      fn(_, _) { process.sleep(200) },
    )
  assert lapsed.status == occurrence.Expired(cause: DeadlinePassed)
  assert occurrence.ended_before(lapsed) != None
  assert followers.settlement(lapsed) == Ok(domain.Superseded)
  app.stop(a)
}
