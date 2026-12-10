//// A write the record or the seller depends on that fails is not taken for
//// done: the job waits for the store and writes again.

import decisions
import decisions/vocabulary
import decisions_postgres
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/option.{Some}
import grind/admin
import grind/job
import payout_desk/app.{type App}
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
/// of the request's attempts: the record is what counts them, so the job
/// waits for the store instead of failing.
pub fn an_unrecorded_run_failure_spends_no_attempt_test() {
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
  // Grind counts a snoozed delivery as no attempt.
  assert agent.attempt <= 1
  restore()

  let assert Ok(id) = app.occurrence_of(running, "r-u2", 15_000)
  let known = support.read(running, id)
  assert list.length(known.attempts) == 1
}

/// A record that cannot be read does not count as a record with no failed
/// attempts: the job would drive the request's first run again, which may
/// have failed already. It waits for the record instead and calls no model.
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
  assert agent.state == job.Scheduled
}

/// Evidence that cannot be kept leaves the agent job unfinished: the call
/// is not filed without what its model read, and no attempt is spent or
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
  // Grind counts a snoozed delivery as no attempt.
  assert agent.attempt <= 1
  assert app.occurrence_of(running, "r-u4", 0)
    == Error("the agent has not proposed yet")
  restore()

  let assert Ok(id) = app.occurrence_of(running, "r-u4", 15_000)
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
/// recorded, and the job waits without spending an attempt. Once the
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
  // Snoozed, which Grind counts as no attempt, and delivered again.
  assert agent.state == job.Scheduled || agent.state == job.Executing
  assert agent.attempt <= 1
  assert agent.snooze_count > 0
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

  let assert Ok(id) = app.occurrence_of(running, "r-u5", 15_000)
  let known = support.read(running, id)
  assert known.attempts == []
  // The request's first run, not a retry's.
  let assert vocabulary.RunAction(run: "payout-r-u5", ..) =
    known.recommendation.explanation
  assert list.length(vocabulary.received(known.recommendation.reads)) == 3
  assert evidence_rows(running.db) == 3
}
