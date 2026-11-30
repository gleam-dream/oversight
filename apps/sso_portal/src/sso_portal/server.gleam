//// Start a wisp handler on mist at a loopback port the operating system
//// assigns. The listener keeps that port until it stops; the handler it
//// serves can be replaced while it runs, so nothing that names the address
//// has to wait for the port to be released and bound again.

import gleam/erlang/atom
import gleam/erlang/process.{type Pid, type Subject}
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import gleam/result
import mist
import wisp
import wisp/wisp_mist

pub type Handler =
  fn(wisp.Request) -> wisp.Response

/// The PID identifies the application owner of the Mist supervision tree.
/// `port` is the port the listener bound, held until `stop`.
pub type Server {
  Server(pid: Pid, port: Int, owner: Subject(Message))
}

pub opaque type Message {
  Current(reply: Subject(Handler))
  Serve(handler: Handler, reply: Subject(Nil))
  Exited(process.ExitMessage)
}

type State {
  State(listener: Pid, handler: Handler)
}

pub type Tls {
  Tls(certfile: String, keyfile: String)
}

/// Serve `handler` on 127.0.0.1 at an OS-assigned port, optionally over TLS.
pub fn start(
  handler: Handler,
  secret_key_base: String,
  tls: Option(Tls),
) -> Result(Server, String) {
  start_on(handler, secret_key_base, 0, tls)
}

/// Serve `handler` on 127.0.0.1 at `port` (0: an OS-assigned port).
pub fn start_on(
  handler: Handler,
  secret_key_base: String,
  port: Int,
  tls: Option(Tls),
) -> Result(Server, String) {
  // Failed OTP supervisor startup can send a linked exit after returning an
  // error. Only this owner traps it; the caller's process flags stay unchanged.
  actor.new_with_initialiser(30_000, fn(owner) {
    process.trap_exits(True)
    // Each request runs the handler the owner holds when it arrives.
    let current = fn(request) {
      process.call(owner, waiting: 5000, sending: Current)(request)
    }
    use #(listener, port) <- result.try(start_listener(
      current,
      secret_key_base,
      port,
      tls,
    ))
    Ok(
      actor.initialised(State(listener:, handler:))
      |> actor.selecting(
        process.new_selector()
        |> process.select(owner)
        |> process.select_trapped_exits(Exited),
      )
      |> actor.returning(#(owner, port)),
    )
  })
  |> actor.on_message(fn(state, message) {
    case message {
      Current(reply:) -> {
        process.send(reply, state.handler)
        actor.continue(state)
      }
      Serve(handler:, reply:) -> {
        process.send(reply, Nil)
        actor.continue(State(..state, handler:))
      }
      Exited(exit) ->
        case exit.pid == state.listener {
          True ->
            case exit.reason {
              process.Normal -> actor.stop()
              _ -> actor.stop_abnormal("SSO listener stopped unexpectedly")
            }
          False -> {
            // Explicit stop and caller death both retire the owned Mist subtree.
            stop_process(state.listener)
            actor.stop()
          }
        }
    }
  })
  |> actor.start()
  |> result.map(fn(started) {
    let #(owner, port) = started.data
    Server(pid: started.pid, port:, owner:)
  })
  |> result.map_error(fn(error) {
    case error {
      actor.InitFailed(message) -> message
      _ -> "mist did not start"
    }
  })
}

/// Serve `handler` from now on, on the same listener and port. A request
/// that arrives after `serve` returns runs `handler`.
pub fn serve(server: Server, handler: Handler) -> Nil {
  process.call(server.owner, waiting: 5000, sending: Serve(handler, _))
}

fn start_listener(
  handler: Handler,
  secret_key_base: String,
  port: Int,
  tls: Option(Tls),
) -> Result(#(Pid, Int), String) {
  let ports = process.new_subject()
  let builder =
    wisp_mist.handler(handler, secret_key_base)
    |> mist.new
    |> mist.bind("127.0.0.1")
    |> mist.port(port)
    |> mist.after_start(fn(port, _scheme, _ip) { process.send(ports, port) })
  let builder = case tls {
    Some(Tls(certfile:, keyfile:)) ->
      mist.with_tls(builder, certfile:, keyfile:)
    None -> builder
  }
  use started <- result.try(
    mist.start(builder) |> result.replace_error("mist did not start"),
  )
  case process.receive(ports, 5000) {
    Ok(port) -> Ok(#(started.pid, port))
    Error(Nil) -> {
      stop_process(started.pid)
      Error("no port reported")
    }
  }
}

/// Stop the server without taking the caller down with it, and wait until
/// its listener is gone.
pub fn stop(server: Server) -> Nil {
  stop_process(server.pid)
}

fn stop_process(pid: Pid) -> Nil {
  let monitor = process.monitor(pid)
  process.unlink(pid)
  // `shutdown`, not `kill`: supervisors stop children quietly.
  exit(pid, atom.create("shutdown"))
  // A child may use its own five-second shutdown allowance before the
  // supervisor closes the listener. Do not treat a timed-out wait as stopped.
  let assert Ok(Nil) =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(30_000)
  Nil
}

@external(erlang, "erlang", "exit")
fn exit(pid: Pid, reason: atom.Atom) -> Bool
