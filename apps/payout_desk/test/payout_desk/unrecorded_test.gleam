//// A write the record or the seller depends on that fails is not taken for
//// done: the job waits for the store and writes again. The agent job counts
//// such a delivery as an attempt, never as one of the request's tries, and
//// a job that ends for good abandons the request's key.

import decisions
import decisions/ending
import decisions/vocabulary
import decisions_postgres
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleam/time/duration
import grind
import grind/admin
import grind/job
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/domain
import payout_desk/jobs
import payout_desk/world
import pog
import support

/// Makes every insert into `table` that `when` matches fail, the way a
/// database fault would. Returns the function that removes the fault.
fn refuse_insert(
  db: pog.Connection,
  table: String,
  when: String,
) -> fn() -> Nil {
  let run = fn(sql) {
    let assert Ok(_) = pog.query(sql) |> pog.execute(db)
    Nil
  }
  run(
    "CREATE FUNCTION refuse_insert() RETURNS trigger AS $$
     BEGIN RAISE EXCEPTION 'store fault'; END $$ LANGUAGE plpgsql",
  )
  run("CREATE TRIGGER refuse_insert BEFORE INSERT ON " <> table <> "
     FOR EACH ROW WHEN (" <> when <> ") EXECUTE FUNCTION refuse_insert()")
  fn() {
    run("DROP TRIGGER refuse_insert ON " <> table)
    run("DROP FUNCTION refuse_insert()")
  }
}

/// The jobs of `worker` that have finished, run twice or snoozed.
fn ran(running: App, worker: String) -> List(admin.JobSummary) {
  let assert Ok(jobs) =
    admin.list(
      running.jobs,
      admin.query(limit: 100) |> admin.in_queue(jobs.queue),
    )
  list.filter(jobs, fn(summary) {
    summary.worker_id == worker
    && {
      summary.attempt > 1
      || summary.snooze_count > 0
      || option.is_some(summary.finished_at)
    }
  })
}

/// A reply that cannot be stored leaves the tell job unfinished: the seller
/// was not told, so the job does not say "told". Once the store takes the
/// reply, the job tells the seller.
pub fn an_unstored_reply_keeps_the_tell_job_test() {
  use running <- support.with_app("unstored_reply", fn(s) { s })
  let restore = refuse_insert(running.db, "replies", "true")
  let id = support.ask(running, "r-u1", "O-7001", domain.won_by_seller, 4000)
  let assert True =
    support.eventually(20_000, fn() { ran(running, "payout.tell") != [] })
  let assert [tell] = ran(running, "payout.tell")
  assert tell.state != job.Succeeded
  restore()

  let assert Some(told) = support.told(running, id, 20_000)
  assert told.outcome == "paid"
}

/// A failed agent run whose failure cannot be recorded does not spend one
/// of the request's tries: the record is what counts them. The job counts
/// the delivery as a failed attempt, not a snooze, and tries again after a
/// backoff.
pub fn an_unrecorded_run_failure_is_a_counted_attempt_and_no_try_test() {
  let key = "unrecorded-" <> int.to_string(support.unique())
  use running <- support.with_app("unrecorded_failure", fn(s) {
    app.Settings(..s, model_fault: fn() { support.once(key) })
  })
  let restore =
    refuse_insert(
      running.db,
      "decisions_entries",
      "NEW.kind = 'attempt_failed'",
    )
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7002",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-u2", "O-7002"),
      requested_by: world.fiona,
    )
  let assert True =
    support.eventually(10_000, fn() { ran(running, "payout.agent") != [] })
  let assert [agent] = ran(running, "payout.agent")
  assert agent.state != job.Succeeded
  assert agent.snooze_count == 0
  restore()

  let assert Ok(id) = app.occurrence_of(running, "r-u2", 30_000)
  let known = support.read(running, id)
  assert list.length(known.attempts) == 1
}

/// A record that cannot be read does not count as a record with no failed
/// attempts: the job would drive the request's first run again, which may
/// have failed already. It fails the delivery, a counted attempt, and calls
/// no model.
pub fn an_unreadable_record_drives_no_run_test() {
  let calls = process.new_subject()
  use running <- support.with_app("unreadable_record", fn(s) {
    app.Settings(..s, model_fault: fn() {
      process.send(calls, Nil)
      False
    })
  })
  // Every entry stored under the request's key is unreadable.
  let assert Ok(_) =
    pog.query(
      "CREATE FUNCTION garble() RETURNS trigger AS $$
       BEGIN NEW.event := 'not json'; RETURN NEW; END $$ LANGUAGE plpgsql",
    )
    |> pog.execute(running.db)
  let assert Ok(_) =
    pog.query("CREATE TRIGGER garble BEFORE INSERT ON decisions_entries
       FOR EACH ROW WHEN (NEW.occurrence_id = '" <> decisions.key_to_string(
      support.payout_key("r-u3"),
    ) <> "') EXECUTE FUNCTION garble()")
    |> pog.execute(running.db)
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7003",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-u3", "O-7003"),
      requested_by: world.fiona,
    )
  let assert True =
    support.eventually(10_000, fn() { ran(running, "payout.agent") != [] })
  assert process.receive(calls, 0) == Error(Nil)
  let assert [agent] = ran(running, "payout.agent")
  assert agent.state == job.Retryable || agent.state == job.Executing
}

/// Evidence that cannot be kept leaves the agent job unfinished: the call
/// is not filed without what its model read, and no try is spent or
/// recorded. Once the store takes the evidence, the job files the payout
/// from the same run.
pub fn unkept_evidence_keeps_the_agent_job_test() {
  use running <- support.with_app("unkept_evidence", fn(s) { s })
  let restore = refuse_insert(running.db, "evidence", "true")
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7004",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-u4", "O-7004"),
      requested_by: world.fiona,
    )
  let assert True =
    support.eventually(10_000, fn() { ran(running, "payout.agent") != [] })
  let assert [agent] = ran(running, "payout.agent")
  assert agent.state != job.Succeeded
  assert app.occurrence_of(running, "r-u4", 0)
    == Error("the agent has not proposed yet")
  restore()

  let assert Ok(id) = app.occurrence_of(running, "r-u4", 30_000)
  let known = support.read(running, id)
  assert known.attempts == []
  assert list.length(vocabulary.received(known.recommendation.reads)) == 3
}

/// Makes the evidence table keep every row under another revision than the
/// one it was given, the way a store that misfiles what it takes would: the
/// insert succeeds, and reading the row back by its reference finds
/// nothing. Returns the function that removes the fault.
fn misfile_evidence(db: pog.Connection) -> fn() -> Nil {
  let run = fn(sql) {
    let assert Ok(_) = pog.query(sql) |> pog.execute(db)
    Nil
  }
  run(
    "CREATE FUNCTION misfile() RETURNS trigger AS $$
     BEGIN NEW.revision := NEW.revision || '-misfiled'; RETURN NEW; END $$
     LANGUAGE plpgsql",
  )
  run(
    "CREATE TRIGGER misfile BEFORE INSERT ON evidence
     FOR EACH ROW EXECUTE FUNCTION misfile()",
  )
  fn() {
    run("DROP TRIGGER misfile ON evidence")
    run("DROP FUNCTION misfile()")
  }
}

fn evidence_rows(db: pog.Connection) -> Int {
  let assert Ok(pog.Returned(rows: [count], ..)) =
    pog.query("SELECT count(*)::int FROM evidence")
    |> pog.returning(decode.at([0], decode.int))
    |> pog.execute(db)
  count
}

/// Evidence that is kept and cannot be read back leaves the agent job
/// unfinished. The admitting job reads each read's content back to check
/// it is its tool's value; when that fails, its transaction rolls back
/// with the evidence it had kept, so no payout and no failed attempt is
/// recorded, and the job tries again without spending a try. Once the
/// store reads back what it keeps, the job files the payout from the same
/// run.
pub fn evidence_not_read_back_keeps_the_agent_job_test() {
  use running <- support.with_app("unread_evidence", fn(s) { s })
  let restore = misfile_evidence(running.db)
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7005",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-u5", "O-7005"),
      requested_by: world.fiona,
    )
  let assert True =
    support.eventually(10_000, fn() { ran(running, "payout.agent") != [] })
  let assert [agent] = ran(running, "payout.agent")
  // A counted attempt, delivered again after a backoff.
  assert agent.state == job.Retryable || agent.state == job.Executing
  assert agent.snooze_count == 0
  // Nothing of the admission was committed: no payout, no failed attempt,
  // and none of the evidence the transaction had kept.
  assert app.occurrence_of(running, "r-u5", 0)
    == Error("the agent has not proposed yet")
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key("r-u5"),
    ))
  assert pending.attempts == []
  assert evidence_rows(running.db) == 0
  restore()

  let assert Ok(id) = app.occurrence_of(running, "r-u5", 30_000)
  let known = support.read(running, id)
  assert known.attempts == []
  // The request's first run, not a retry's.
  let assert vocabulary.RunAction(run: "payout-r-u5", ..) =
    known.recommendation.explanation
  assert list.length(vocabulary.received(known.recommendation.reads)) == 3
  assert evidence_rows(running.db) == 3
}

/// Run an agent job for `request`, for at most five seconds.
fn agent_job(
  running: App,
  request: domain.Request,
  attempts attempts: Int,
) -> grind.Outcome(String, String) {
  let assert Ok(grind.Inserted(handle)) =
    grind.submit(
      running.jobs,
      job.new(jobs.agent_worker(running.deps), request.id)
        |> job.with_queue(jobs.queue)
        |> job.with_max_attempts(attempts),
    )
  let assert Ok(outcome) =
    grind.await(running.jobs, handle, within: duration.seconds(5))
  outcome
}

/// Expect a payout for `request` with no agent job, so only the deliveries
/// a test makes run.
fn expected_without_job(running: App, request: domain.Request) -> Nil {
  let assert Ok(decisions.Open(_)) =
    decisions_postgres.transaction(running.deps.pool, decisions.expect(
      app.payout_desk(running),
      _,
      key: support.payout_key(request.id),
      expectation: decisions.expectation(
        trigger: vocabulary.Trigger("request", request.id),
        about: vocabulary.Subject("seller", request.seller),
        recommend_by: decisions.Within(duration.hours(48)),
        tries: running.deps.tries,
      ),
    ))
  Nil
}

/// A request's agent job spends its last counted attempt while the store
/// refuses to record its run's failure. The job's ending abandons the
/// request's key with why the job ended, in one transaction; the
/// key does not wait for its deadline, and the seller is told at once that
/// no payout could be proposed. None of the request's tries was spent.
pub fn a_request_whose_job_ends_for_good_is_abandoned_test() {
  use running <- support.with_app("job_ends", fn(s) {
    app.Settings(..s, model_fault: fn() { True })
  })
  let restore =
    refuse_insert(
      running.db,
      "decisions_entries",
      "NEW.kind = 'attempt_failed'",
    )
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-7006",
      status: "partial",
      owed_cents: 8000,
      fee_cents: 2000,
    )
  let request = world.request("r-u6", "O-7006")
  let assert Ok(db.Recorded) = db.put_request(running.db, request, world.fiona)
  expected_without_job(running, request)

  let assert grind.Failed(grind.Business(reason), ..) =
    agent_job(running, request, attempts: 1)
  assert string.starts_with(reason, "the failed try was not recorded")
  restore()

  let key = decisions.key_to_string(support.payout_key(request.id))
  let assert Some(told) = support.told(running, key, 20_000)
  assert told.outcome == "not_proposed"
  assert told.message
    == "Dora, we could not prepare a payout for your request; nothing was paid."
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request.id),
    ))
  assert pending.attempts == []
  let assert Some(ending.Abandoned(why)) = pending.ended
  assert string.contains(why, "the agent job ended: the failed try")
}

/// A request that its record expects and whose row is not there is
/// discarded, and its key is abandoned with it rather than waiting for the
/// deadline.
pub fn a_discarded_agent_job_abandons_its_key_test() {
  use running <- support.with_app("job_discarded", fn(s) { s })
  let request = world.request("r-u7", "O-7007")
  expected_without_job(running, request)

  let assert grind.Discarded(_) = agent_job(running, request, attempts: 20)
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request.id),
    ))
  let assert Some(ending.Abandoned(why)) = pending.ended
  assert string.contains(why, "the agent job ended: not found")
}

/// The agent job ends with its key or not at all: while the store refuses
/// the abandon, the job is not over and the key is still open.
pub fn an_agent_job_does_not_end_without_its_key_test() {
  use running <- support.with_app("job_not_ended", fn(s) { s })
  let request = world.request("r-u8", "O-7008")
  expected_without_job(running, request)
  let restore = refuse_insert(running.db, "decisions_entries", "true")

  let assert grind.Pending(job.Executing) =
    agent_job(running, request, attempts: 20)
  restore()
  let assert Ok(decisions.NotBegun(pending)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key: support.payout_key(request.id),
    ))
  assert pending.ended == None
}
