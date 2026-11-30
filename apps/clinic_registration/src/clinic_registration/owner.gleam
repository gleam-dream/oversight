//// A process that starts linked servers (Mist listeners, a pool) and ends
//// them in order. Each server is started from the owner, so the owner is
//// its parent; `stop` makes the owner exit with `shutdown`, which a
//// supervisor treats as its parent asking it to stop: it stops its
//// children and reports nothing.

import gleam/erlang/atom
import gleam/erlang/process.{type Pid, type Subject}

pub opaque type Owner {
  Owner(pid: Pid, stop: Subject(Nil))
}

/// Run `start` in a new owner process and return what it returned.
pub fn start(start: fn() -> Result(a, String)) -> Result(#(a, Owner), String) {
  start_within(start, within: 10_000)
}

/// `start`, waiting at most `within` milliseconds for it to return.
pub fn start_within(
  start: fn() -> Result(a, String),
  within within: Int,
) -> Result(#(a, Owner), String) {
  let reply = process.new_subject()
  let pid =
    process.spawn_unlinked(fn() {
      let stop = process.new_subject()
      process.send(reply, #(start(), stop))
      let _ = process.receive_forever(stop)
      exit_shutdown()
    })
  case process.receive(reply, within) {
    Ok(#(Ok(value), signal)) -> Ok(#(value, Owner(pid:, stop: signal)))
    // A failed start stops the owner, and with it what the start linked to
    // it, such as a listener that had already bound.
    Ok(#(Error(reason), signal)) -> {
      stop(Owner(pid:, stop: signal))
      Error(reason)
    }
    // A start still running when the wait ends is stopped the same way:
    // nobody will hold an `Owner` for it.
    Error(Nil) -> {
      terminate(pid)
      Error("the owner process did not start")
    }
  }
}

fn terminate(pid: Pid) -> Nil {
  let monitor = process.monitor(pid)
  exit(pid, atom.create("shutdown"))
  let _ =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(5000)
  Nil
}

@external(erlang, "erlang", "exit")
fn exit(pid: Pid, reason: atom.Atom) -> Bool

/// Stop everything the owner started, and wait until the owner is gone.
pub fn stop(owner: Owner) -> Nil {
  let monitor = process.monitor(owner.pid)
  process.send(owner.stop, Nil)
  let _ =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(5000)
  Nil
}

@external(erlang, "clinic_registration_ffi", "exit_shutdown")
fn exit_shutdown() -> Nil
