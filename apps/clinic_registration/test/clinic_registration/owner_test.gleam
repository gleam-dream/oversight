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

/// A start that outlasts the caller's wait is stopped too, with what it had
/// linked so far, so no listener stays bound for an owner nobody holds.
pub fn a_start_that_outlasts_the_wait_is_stopped_test() {
  let started = process.new_subject()
  let assert Error(_) =
    owner.start_within(
      fn() {
        process.send(started, process.spawn(fn() { process.sleep_forever() }))
        process.sleep(500)
        Error("late")
      },
      within: 100,
    )
  let assert Ok(child) = process.receive(started, 1000)
  let monitor = process.monitor(child)
  let stopped =
    process.new_selector()
    |> process.select_specific_monitor(monitor, fn(_) { Nil })
    |> process.selector_receive(2000)
  assert stopped == Ok(Nil)
}
