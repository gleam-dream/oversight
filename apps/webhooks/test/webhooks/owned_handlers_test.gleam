//// The telemetry collector's process owns its handlers.

import gleam/erlang/process
import gleam/list
import gleam/string
import sinal
import webhooks/receiver
import webhooks/support
import webhooks/telemetry

/// How many events the Sinal subscriptions whose stable id starts with
/// `prefix` observe. Sinal 0.3 keeps subscriptions in its own table, so
/// native telemetry lists one bridge per event and none of these ids.
fn collector_handlers(prefix: String) -> Int {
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

/// The collector's handlers record a delivery while the service runs, and
/// once the service stops they are detached and the collector holds
/// nothing.
pub fn telemetry_handlers_live_as_long_as_the_service_test() {
  let collector = {
    use svc <- support.with_service(support.options())
    let rx = receiver.start()
    let assert Ok(#(_, secret)) =
      support.subscribe(svc, "ops", receiver.url(rx, "/ok"))
    receiver.trust(rx, "/ok", secret)
    let raw = "{\"type\":\"order.created\",\"id\":\"evt_owned\",\"data\":{}}"
    let assert [#(delivery_id, _)] = support.publish(svc, "ops", raw)
    assert support.drain(svc) == Ok(1)
    support.settle()
    assert telemetry.trace(svc.collector, delivery_id) != []
    svc.collector
  }
  assert eventually(2000, fn() {
    collector_handlers("sinal/collector:webhooks_telemetry") == 0
  })
  assert telemetry.lines(collector) == []
}

fn eventually(within: Int, ready: fn() -> Bool) -> Bool {
  case ready() {
    True -> True
    False if within <= 0 -> False
    False -> {
      process.sleep(25)
      eventually(within - 25, ready)
    }
  }
}
