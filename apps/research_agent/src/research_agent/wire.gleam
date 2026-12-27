//// Adapters from one Blueprint codec to the codec types of Grind and Saga,
//// so a value has one wire definition (`domain`, `jobs`, `publish`) and the
//// two durable runtimes only differ in the version they stamp on it.
////
//// Both read text that they stored themselves, so it is read without
//// json_blueprint's limits for untrusted input.

import gleam/result
import grind/worker
import json/blueprint/codec
import json/blueprint/value
import saga/codec as saga_codec

/// A Grind codec. A value the codec cannot encode (a refinement it fails)
/// is rejected by Grind: `submit` returns `InvalidInput`, and a handler
/// output or error ends the job as a runtime failure.
pub fn grind(version: String, c: codec.Codec(a)) -> worker.Codec(a) {
  worker.json_codec(
    encode: fn(item) {
      codec.to_json(c, item) |> result.map_error(codec.describe_encode_error)
    },
    decode: read(c, _),
  )
  |> worker.with_codec_version(version)
}

/// A Saga codec over the same JSON.
pub fn saga(version: String, c: codec.Codec(a)) -> saga_codec.Codec(a) {
  saga_codec.new(
    version,
    fn(item) {
      codec.encode_json(c, item)
      |> result.map_error(codec.describe_encode_error)
    },
    read(c, _),
  )
}

fn read(c: codec.Codec(a), text: String) -> Result(a, String) {
  codec.decode_json_with_limits(c, text, value.unlimited())
  |> result.map_error(codec.describe_decode_error)
}
