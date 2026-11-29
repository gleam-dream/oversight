//// A request handler a listener serves before the handler exists.
////
//// A listener binds port 0, so its port is the one the operating system
//// gave it and holds until it stops. What it serves can need that address
//// first: a token audience or an OpenID redirect URI names the port. The
//// listener serves `handler`, which answers with `waiting` until `install`
//// puts the real handler in place.

import gleam/erlang/process.{type Subject}
import gleam/otp/actor
import gleam/result

pub opaque type Routed(request, response) {
  Routed(holder: Subject(Message(request, response)))
}

type Message(request, response) {
  Current(reply: Subject(fn(request) -> response))
  Install(handler: fn(request) -> response, reply: Subject(Nil))
  Stop
}

/// Start the holder, linked to the caller, serving `waiting`.
pub fn start(
  waiting: fn(request) -> response,
) -> Result(Routed(request, response), String) {
  actor.new(waiting)
  |> actor.on_message(fn(handler, message) {
    case message {
      Current(reply:) -> {
        process.send(reply, handler)
        actor.continue(handler)
      }
      Install(handler:, reply:) -> {
        process.send(reply, Nil)
        actor.continue(handler)
      }
      Stop -> actor.stop()
    }
  })
  |> actor.start
  |> result.map(fn(started) { Routed(holder: started.data) })
  |> result.replace_error("the request holder did not start")
}

/// The handler to give the listener: each request runs the handler
/// installed when it arrives.
pub fn handler(routed: Routed(request, response)) -> fn(request) -> response {
  fn(request) {
    process.call(routed.holder, waiting: 5000, sending: Current)(request)
  }
}

/// Serve `handler` from now on. A request that arrives after `install`
/// returns runs it.
pub fn install(
  routed: Routed(request, response),
  handler: fn(request) -> response,
) -> Nil {
  process.call(routed.holder, waiting: 5000, sending: Install(handler, _))
}

/// Stop the holder. Requests that arrive afterwards fail.
pub fn stop(routed: Routed(request, response)) -> Nil {
  process.send(routed.holder, Stop)
}
