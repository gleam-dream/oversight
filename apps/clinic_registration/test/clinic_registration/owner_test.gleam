//// The owner process: a start that fails stops the owner, and with it what
//// the start linked to the owner, such as a bound listener.

import clinic_registration/owner
import gleam/erlang/process

pub fn a_failed_start_stops_what_it_started_test() {
  let started = process.new_subject()
  let assert Error("refused") =
    owner.start(fn() {
      process.send(started, process.spawn(fn() { process.sleep_forever() }))
      Error("refused")
    })
  let assert Ok(child) = process.receive(started, 1000)
  let monitor = process.monitor(child)
  let stopped =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(2000)
  assert stopped == Ok(Nil)
}
