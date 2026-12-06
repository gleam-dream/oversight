//// How the card and a replay reach what the agent read. The agent's read
//// tools read the marketplace themselves (`agent`), and the admitting job
//// keeps what the model received as evidence (`jobs`).
////
//// - `content`: what the record names, as it was read: the card
////   (`decisions/view`) and the export (`decisions/learning`) resolve every
////   reference through it, whatever the world says now.
//// - `latest`: the revision the world holds now, so a card flags an input
////   that changed after the model read it.
////
//// A record names a read by its tool and its question as canonical JSON;
//// one written before the reads were derived from the run named it by a
//// bare id. `content` resolves either by the reference as recorded, and
//// `latest` answers either through `domain.asked_about`.

import decisions/model
import decisions/vocabulary.{type Ref}
import gleam/result
import json/blueprint/codec
import payout_desk/db
import payout_desk/domain
import pog

/// What the read tool `name` answers now about `id`, as its output codec
/// encodes it: the text Fabric records as the tool's result.
pub fn fetch(
  db: pog.Connection,
  name: String,
  id: String,
) -> Result(String, String) {
  case name {
    _ if name == domain.read_order ->
      db.order(db, id)
      |> result.map_error(db.describe)
      |> result.try(encode(domain.order_codec(), _))
    _ if name == domain.read_dispute ->
      db.dispute(db, id)
      |> result.map_error(db.describe)
      |> result.try(encode(domain.dispute_codec(), _))
    _ if name == domain.read_history ->
      db.history(db, id)
      |> result.map_error(db.describe)
      |> result.try(encode(domain.history_codec(), _))
    _ -> Error("no read named " <> name)
  }
}

fn encode(codec: codec.Codec(a), value: a) -> Result(String, String) {
  codec.encode_json(codec, value)
  |> result.map_error(codec.describe_encode_error)
}

/// The content behind a reference the record names: a request, or the
/// evidence a read was captured as.
pub fn content(db: pog.Connection) -> fn(Ref) -> Result(String, model.Failure) {
  fn(ref: Ref) {
    case ref.kind {
      "request" ->
        db.request(db, ref.id)
        |> result.map(fn(found) { { db.request_document(found.0) }.1 })
        |> result.replace_error(Nil)
      _ -> db.evidence().get(db, ref) |> result.replace_error(Nil)
    }
    |> result.replace_error(model.failure(model.NotRecorded(ref.kind, ref.id)))
  }
}

/// The revision an input has now: a read is answered again and digested,
/// as its evidence is named. The reference's argument is the question as
/// the record names it, of either generation.
pub fn latest(db: pog.Connection) -> fn(Ref) -> String {
  fn(ref: Ref) {
    case ref.kind {
      "request" -> ref.revision
      kind ->
        case fetch(db, kind, domain.asked_about(kind, ref.id)) {
          Ok(body) -> model.digest(body)
          Error(_) -> ref.revision
        }
    }
  }
}
