//// The collector's process owns the telemetry handlers.

import gleam/list
import gleam/string
import moderation_desk/app
import moderation_desk/scripted
import sinal
import support

/// How many events the Sinal subscriptions whose stable id starts with
/// `prefix` observe. Sinal 0.3 keeps subscriptions in its own table, so
/// native telemetry lists one bridge per event and none of these ids.
fn handlers(prefix: String) -> Int {
  sinal.handlers()
  |> list.filter(fn(handler) {
    case handler.name {
      sinal.StableId(id) -> string.starts_with(id, prefix)
      sinal.Labelled(_) | sinal.Anonymous -> False
    }
  })
  |> list.flat_map(fn(handler) { handler.events })
  |> list.length
}

/// The handlers are attached by the collector while it starts: all twelve
/// are there while the application runs and count what it does, and sinal
/// detaches them once the application stops.
pub fn telemetry_handlers_live_as_long_as_the_application_test() {
  let a = support.start(app.config())
  let source = app.source(a) <> ":"
  assert handlers(source) == 12
  let post = scripted.post(1)
  support.receive_all(a, [post])
  support.settle(a, [post], within: 5000)
  assert app.numbers(a).received == 1
  app.stop(a)
  assert app.wait_until(fn() { handlers(source) == 0 }, within: 2000)
}
