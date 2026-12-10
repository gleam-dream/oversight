//// What follows a settlement. The runtime's dispatcher calls `settled`
//// once per settled record, in the transaction that marks the
//// settlement delivered, so the post's visibility, the author's strike,
//// the safety case and the author's notification commit with that mark
//// or not at all.

import decisions.{type HandlerFailure}
import decisions/ending.{Abandoned, DeadlinePassed, GaveUp, Recalled, Superseded}
import decisions/occurrence.{type Occurrence}
import decisions_otp/store.{type Tx}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import moderation_desk/domain.{type Action, type Settlement}
import moderation_desk/point
import moderation_desk/wiring

/// The platform's reading of how an occurrence ended. `Error` for one
/// that has not settled.
pub fn settlement(known: Occurrence(Action)) -> Result(Settlement, Nil) {
  case known.status {
    occurrence.Released(final:, ..) -> Ok(domain.Decided(final))
    // The gated tool refused a verdict on it: it ended for every
    // moderator, unreleased.
    occurrence.Expired(cause: Superseded(event))
      if event == point.release_refused
    -> Ok(domain.Unreleased(domain.ReleaseRefused))
    occurrence.Expired(cause: Superseded(_)) -> Ok(domain.Superseded)
    // Only a bundle recalls, and only an occurrence it handed over. No
    // bundle point hands an item to this one, so this never arrives; a
    // recall would end the occurrence as a supersession does, with nothing
    // for the platform to do.
    occurrence.Expired(cause: Recalled) -> Ok(domain.Superseded)
    // A recommendation that came after its expectation ended begins
    // expired with that ending, and nobody was asked about it. One
    // abandoned (a payload that named no revision in the store), given up
    // or lapsed has the post wait for its next revision, as a give-up
    // before any recommendation does.
    occurrence.Expired(cause: Abandoned(_))
    | occurrence.Expired(cause: GaveUp(_)) -> Ok(domain.Superseded)
    occurrence.Expired(cause: DeadlinePassed) ->
      case occurrence.ended_before(known) {
        Some(_) -> Ok(domain.Superseded)
        None -> Ok(domain.Unreleased(domain.NobodyDecided))
      }
    occurrence.Rejected(..) -> Ok(domain.Unreleased(domain.ModeratorRejected))
    occurrence.Withdrawn(_) -> Ok(domain.TakenBack)
    occurrence.Refused(_) -> Ok(domain.Unreleased(domain.ReleaseRefused))
    occurrence.Recommended(_)
    | occurrence.Awaiting(_)
    | occurrence.WaitingForReturns
    | occurrence.Accepted(..)
    | occurrence.Held(..) -> Error(Nil)
  }
}

/// The revision of the post an occurrence is about, from its context.
pub fn revision_of(known: Occurrence(Action)) -> Result(Int, Nil) {
  list.find(known.context.refs, fn(ref) { ref.kind == "post" })
  |> result.try(fn(ref) { int.parse(ref.revision) })
}

/// Apply a settlement to the platform's state. A settlement about a
/// revision an edit has since replaced changes nothing: the edit's own
/// decision will. An edit supersedes what is expected, waiting or held,
/// but not what is released: a release committed just before the edit
/// can have its settlement delivered just after it, and that one must not
/// overwrite the new revision's visibility. A settlement about a post that
/// no longer exists changes nothing.
///
/// A record that ended before it began recommended nothing, so nothing
/// follows it and the post stays pending: an edit superseded it, and the
/// edit's own decision will; or its tries were given up, or it lapsed,
/// and the post waits for an operator or its next revision.
pub fn settled(
  tx: Tx,
  record: decisions.Record(Action),
) -> Result(Nil, HandlerFailure) {
  case record {
    decisions.Begun(known) -> occurrence_settled(tx, known)
    decisions.NotBegun(_) -> Ok(Nil)
  }
}

fn occurrence_settled(
  tx: Tx,
  known: Occurrence(Action),
) -> Result(Nil, HandlerFailure) {
  use found <- result.try(
    settlement(known)
    |> result.replace_error(decisions.ApplicationFailed(
      "the occurrence "
      <> decisions.key_to_string(known.id)
      <> " has not settled",
    )),
  )
  let post_id = known.subject.id
  use Nil <- result.try(
    wiring.lock_visibility(tx, post_id)
    |> result.map_error(fn(error) {
      decisions.DeskRefused(decisions.StoreFailed(error))
    }),
  )
  // A post that no longer exists has nothing to show, hide or notify
  // about: the record keeps how its decision ended. This is how a card
  // ends when the gated tool refused a verdict because the post was gone.
  case wiring.post(tx, post_id) {
    Error(Nil) -> Ok(Nil)
    Ok(post) -> follow(tx, known, found, post)
  }
}

fn follow(
  tx: Tx,
  known: Occurrence(Action),
  found: Settlement,
  post: domain.Post,
) -> Result(Nil, HandlerFailure) {
  let post_id = post.id
  case revision_of(known) == Ok(post.revision) {
    False -> Ok(Nil)
    True -> {
      let consequence = domain.consequence(found)
      case consequence.visibility {
        Some(visibility) -> wiring.set_visibility(tx, post_id, visibility)
        None -> Nil
      }
      case consequence.strike, wiring.author(tx, post.author) {
        True, Ok(author) -> wiring.put_author(tx, domain.strike(author, by: 1))
        _, _ -> Nil
      }
      case found {
        domain.Decided(domain.Escalate(reason)) ->
          store.put(tx, wiring.safety, post_id, reason)
        _ -> Nil
      }
      case consequence.notify {
        Some(notification) -> wiring.notify(tx, post_id, known.id, notification)
        None -> Nil
      }
      Ok(Nil)
    }
  }
}
