//// The research job: one Grind job drives one Fabric run to its end and
//// then the durable publication saga.
////
//// Who owns what:
//// - Grind owns delivery: the job, its lease, its retries and its final
////   state. A job whose node died is replayed after its lease expires
////   (`ReplayAfterLeaseExpiry`), because everything it does is resumable.
//// - Fabric owns the conversation: every turn and tool result is committed
////   to `fabric_runs` (fabric_postgres) before the next step, so a replayed
////   job `recover`s the run and continues from the last commit.
//// - Saga owns the publication's effects and their compensation, with its
////   checkpoint in `saga_executions` (saga_postgres).
//// - The app owns one join: the `research` row names the Grind job, which
////   Grind issues. The run id derives from the job (`run_id`), so a replayed
////   job starts its run idempotently and no row names the run.

import exception
import fabric
import fabric/agent.{type Agent}
import fabric/run
import fabric/store.{type Store}
import fabric_sandbox.{type Sandbox}
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/option.{type Option, Some}
import gleam/result
import gleam/time/duration
import grind/worker.{type Worker}
import http_gun
import json/blueprint/codec
import pog
import research_agent/db
import research_agent/domain.{type Published, type Research, Article}
import research_agent/events
import research_agent/publish
import research_agent/researcher.{type Context, type Endpoints}
import research_agent/telemetry.{type Telemetry}
import research_agent/wire
import saga/durable
import saga/outcome
import saga/storage.{type Storage}
import sinal/correlation.{type Correlation}

pub const queue = "research"

/// Everything a job handler needs, captured when the worker is defined. The
/// research table is reached through `worker.connection`, Grind's own pool.
pub type Deps {
  Deps(
    runs: Store,
    agent: Agent(Context, domain.Answer),
    context: Context,
    http: http_gun.Client,
    sagas: Storage,
    endpoints: Endpoints,
    /// Holds each run's Lua workspace until `release`.
    sandbox: Sandbox,
    /// Reads an ended run's record to find its sub-agents before their
    /// workspaces are released: `fabric.snapshot`.
    snapshot: fn(fabric.Run(Context, domain.Answer)) ->
      Result(run.Snapshot(domain.Answer), fabric.Error),
    publisher: String,
    telemetry: Option(Telemetry),
  )
}

/// The job's typed failure. The worker's error codec keeps it through
/// persistence, so `outcome` returns it and the retry policy sees it.
pub type ResearchError {
  NoSources(reason: String)
  AgentStopped(reason: String)
  Storage(reason: String)
}

fn research_error_codec() -> codec.Codec(ResearchError) {
  codec.union({
    use no_sources <- codec.variant("no_sources", codec.string(), NoSources)
    use agent_stopped <- codec.variant(
      "agent_stopped",
      codec.string(),
      AgentStopped,
    )
    use storage <- codec.variant("storage", codec.string(), Storage)
    codec.match(fn(error) {
      case error {
        NoSources(reason) -> no_sources(reason)
        AgentStopped(reason) -> agent_stopped(reason)
        Storage(reason) -> storage(reason)
      }
    })
  })
}

pub fn worker(deps: Deps) -> Worker(Research, Published, ResearchError) {
  worker.responding(
    "research.run",
    input: wire.grind("research-1", domain.research_codec()),
    output: wire.grind("published-1", domain.published_codec()),
    handle: fn(job, research) { handle(deps, job, research) },
  )
  |> worker.with_error_codec(wire.grind(
    "research-error-2",
    research_error_codec(),
  ))
  |> worker.with_queue(queue)
  |> worker.with_max_attempts(2)
  |> worker.with_retry_policy(fn(error, _attempt) {
    case error {
      // A run that found nothing may succeed later, from a fresh run.
      NoSources(_) -> worker.RetryAfter(duration.milliseconds(200))
      _ -> worker.DoNotRetry
    }
  })
  // Fabric holds the conversation and Saga the publication, so a job whose
  // node died resumes both when Grind runs it again.
  |> worker.with_abandonment(worker.ReplayAfterLeaseExpiry(max_replays: 3))
}

pub fn handle(
  deps: Deps,
  job: worker.Context,
  research: Research,
) -> worker.Response(Published, ResearchError) {
  let conn = worker.connection(job)
  case drive_agent(deps, job, conn, research) {
    Ok(domain.Written(title, body)) -> {
      use <- record(conn, research.id, events.Publishing, title)
      let article = Article(research.id, title, body)
      let published =
        publish.run(
          deps.sagas,
          deps.http,
          deps.publisher,
          article,
          worker.correlation(job),
          timeout: duration.seconds(60),
        )
      case published {
        Ok(report) -> {
          case
            outcome.classify(report, fn(error) {
              error.step <> ": " <> error.detail
            })
          {
            Ok(published) -> {
              use <- record(conn, research.id, events.Published, published.url)
              worker.Succeeded(published)
            }
            Error(outcome.Definitely(detail)) ->
              publication_stopped(conn, research.id, events.Failed, detail)
            Error(outcome.Unknown(detail)) ->
              publication_stopped(conn, research.id, events.Uncertain, detail)
          }
        }
        Error(error) -> {
          let detail =
            "publication not driven: " <> durable.describe_error(error)
          case durable.error_kind(error) {
            // Another runner holds the saga, or the database blinked: the
            // saga's checkpoint is intact, so try again shortly.
            durable.Busy | durable.Transient ->
              worker.Snoozed(after: duration.seconds(1), reason: detail)
            durable.NeedsReconciliation
            | durable.Incompatible
            | durable.Defect -> {
              publication_stopped(conn, research.id, events.Uncertain, detail)
            }
          }
        }
      }
    }
    Ok(domain.NoSources(reason)) -> {
      use <- record(
        conn,
        research.id,
        events.Researching,
        "no sources: " <> reason,
      )
      worker.Failed(NoSources(reason))
    }
    Error(Unavailable(reason)) ->
      worker.Snoozed(after: duration.seconds(1), reason:)
    // The row records the cancellation before any cleanup, so the row and
    // the job agree whatever the cleanup does.
    Error(Cancelled(cleanup)) -> {
      let response =
        record(conn, research.id, events.Cancelled, "", fn() {
          worker.Cancelled("research cancelled")
        })
      cleanup()
      response
    }
    Error(Stopped(reason)) -> {
      use <- record(conn, research.id, events.Failed, reason)
      worker.Failed(AgentStopped(reason))
    }
  }
}

fn publication_stopped(
  conn: pog.Connection,
  id: String,
  state: events.State,
  detail: String,
) -> worker.Response(Published, ResearchError) {
  use <- record(conn, id, state, detail)
  case state {
    events.Failed -> worker.Discarded(detail)
    _ -> worker.Uncertain(detail)
  }
}

/// Moves the research row to `state`, then answers what `next` answers.
/// The job never reports a state its row does not hold: when the write
/// fails the job snoozes, and its next delivery resumes the run and the
/// saga from their checkpoints and writes the row again.
fn record(
  conn: pog.Connection,
  id: String,
  state: events.State,
  detail: String,
  next: fn() -> worker.Response(Published, ResearchError),
) -> worker.Response(Published, ResearchError) {
  case db.set_state(conn, id, state, detail) {
    Ok(Nil) -> next()
    Error(reason) ->
      worker.Snoozed(
        after: duration.seconds(1),
        reason: "the research row was not moved to "
          <> events.state_name(state)
          <> ": "
          <> reason,
      )
  }
}

type Ending {
  /// Fabric's store or the research row could not be read or written:
  /// the job tries again.
  Unavailable(reason: String)
  /// The run was cancelled. `cleanup` releases what the run still holds,
  /// best-effort, once the row records the cancellation.
  Cancelled(cleanup: fn() -> Nil)
  Stopped(reason: String)
}

/// The Fabric run of one attempt of a job. Grind's `job_id` is stable across
/// replays and `attempt` counts only business attempts, so a replayed job
/// finds its own run and a retried job (`NoSources`) starts a fresh one.
pub fn run_id(job_id: Int, attempt: Int) -> run.RunId {
  run.id_from_parts("research", [int.to_string(job_id), int.to_string(attempt)])
}

/// Starts the attempt's run, or continues the one a replay already has.
fn drive_agent(
  deps: Deps,
  job: worker.Context,
  conn: pog.Connection,
  research: Research,
) -> Result(domain.Answer, Ending) {
  let id = run_id(worker.job_id(job), worker.attempt(job))
  let correlation = worker.correlation(job)
  use handle <- result.try(start_run(deps, conn, research, id, correlation, 3))
  follow(deps, worker.cancellation(job), handle)
}

fn start_run(
  deps: Deps,
  conn: pog.Connection,
  research: Research,
  id: run.RunId,
  correlation: Correlation,
  tries: Int,
) -> Result(fabric.Run(Context, domain.Answer), Ending) {
  let started =
    fabric.start(
      deps.runs,
      deps.agent,
      id:,
      context: deps.context,
      prompt: domain.prompt(research),
      correlation: Some(correlation),
    )
  case started {
    Ok(handle) -> {
      use Nil <- result.map(
        db.set_state(conn, research.id, events.Researching, "")
        |> result.map_error(Unavailable),
      )
      handle
    }
    // A replay: on a leased store `recover` is safe at any time. It takes
    // over only a free or expired lease, or a lease of this store whose
    // runner is gone, and otherwise just opens the run.
    Error(fabric.AlreadyStarted(_, same_input: True)) -> {
      use handle <- result.try(
        fabric.recover(deps.runs, deps.agent, deps.context, id)
        |> result.map_error(fn(e) {
          Stopped("recover: " <> fabric.describe_error(e))
        }),
      )
      // The first delivery may have started the run and then failed to
      // write `researching`.
      use Nil <- result.map(
        db.resume_research(conn, research.id) |> result.map_error(Unavailable),
      )
      handle
    }
    // The same id may be started again: the first start may have landed
    // (`AlreadyStarted`), and a store that blinks while the taken id is
    // compared answers `StoreUnavailable`, which asks to start again.
    Error(fabric.StartUnconfirmed(..))
      | Error(fabric.StoreUnavailable(_))
      if tries > 1
    -> start_run(deps, conn, research, id, correlation, tries - 1)
    Error(e) -> {
      let detail = "start: " <> fabric.describe_error(e)
      case fabric.error_kind(e) {
        // The store is out of reach, but the id is free or ours: Grind
        // delivers the job again, and the start finds its run.
        fabric.Unavailable | fabric.Retry -> Error(Unavailable(detail))
        // Another start's run holds the id (`same_input: False`), or the
        // id holds a record this Fabric cannot read (`CorruptRecord`,
        // `UnsupportedVersion`): no retry changes that.
        _ -> Error(Stopped(detail))
      }
    }
  }
}

/// Waits for the run, or for Grind's cancellation of the job, whichever
/// comes first.
fn follow(
  deps: Deps,
  cancellation: process.Selector(Nil),
  handle: fabric.Run(Context, domain.Answer),
) -> Result(domain.Answer, Ending) {
  let next = fn(handle) { follow(deps, cancellation, handle) }
  case
    fabric.await_with(handle, within: duration.seconds(5), or: cancellation)
  {
    // Grind committed a cancellation of this job: cancel the run, which
    // kills its model call and closes the LLM stream. Grind ends a job
    // that answers anything under a pending cancellation as cancelled,
    // without delivering it again, so the release here cannot be retried:
    // it runs once, after the row records the cancellation, and a run
    // whose record cannot be read keeps its workspaces until the node
    // stops.
    Ok(fabric.Interrupted(Nil)) ->
      case fabric.cancel(handle) {
        Ok(run.Finished(run.Cancelled)) -> Error(cancelled(deps, handle))
        _ -> next(handle)
      }
    Ok(fabric.Reached(run.Working)) -> next(handle)
    Ok(fabric.Reached(run.Unattended)) ->
      case
        fabric.recover(deps.runs, deps.agent, deps.context, fabric.id(handle))
      {
        Ok(handle) -> next(handle)
        Error(e) -> Error(Stopped("recover: " <> fabric.describe_error(e)))
      }
    // The tools only read and replay (`tool.read`), so an uncertain
    // effect is a read that kept failing: nothing here can settle it.
    Ok(fabric.Reached(run.Suspended([], uncertain))) ->
      Error(Stopped(
        int.to_string(list.length(uncertain)) <> " uncertain tool effects",
      ))
    Ok(fabric.Reached(run.Suspended(approvals, _))) ->
      Error(Stopped(
        int.to_string(list.length(approvals)) <> " unexpected approvals",
      ))
    // However the job learns that the run was cancelled (the cancel above
    // may answer before the run has finished), the row records it first.
    Ok(fabric.Reached(run.Finished(run.Cancelled))) ->
      Error(cancelled(deps, handle))
    Ok(fabric.Reached(run.Finished(outcome))) -> {
      use Nil <- result.try(release(deps, handle))
      case outcome {
        run.Completed(answer) -> Ok(answer)
        other -> Error(Stopped(run.describe_outcome(other)))
      }
    }
    Error(e) -> Error(Stopped("await: " <> fabric.describe_error(e)))
  }
}

/// A cancelled run's ending: its release runs once, best-effort, after the
/// row records the cancellation.
fn cancelled(deps: Deps, handle: fabric.Run(Context, domain.Answer)) -> Ending {
  Cancelled(fn() {
    let _ = release(deps, handle)
    Nil
  })
}

/// Drops the Lua workspaces of an ended run: its drafting sub-agents' first,
/// then its own, which held their final trees for it. The sandbox does not
/// watch runs. A replayed job releases again, which changes nothing.
///
/// The sub-agents come from the run's record. When it cannot be read, no
/// workspace is released and the answer is `Unavailable`: releasing the run
/// alone would leave its sub-agents' workspaces held for good. A finished
/// run's job then tries again; a cancelled job is not delivered again, so
/// its release (in `follow`) is best-effort.
fn release(
  deps: Deps,
  handle: fabric.Run(Context, domain.Answer),
) -> Result(Nil, Ending) {
  use snapshot <- result.map(
    deps.snapshot(handle)
    |> result.map_error(fn(e) {
      Unavailable("release: " <> fabric.describe_error(e))
    }),
  )
  list.each(snapshot.actions, fn(action) {
    option.map(action.child, release_workspace(deps.sandbox, _))
  })
  release_workspace(deps.sandbox, fabric.id(handle))
}

/// Releases one run's workspace without ever crashing the job.
/// `fabric_sandbox.release` sends to the sandbox's registered name, which
/// panics while the sandbox is down or restarting. A sandbox that is down
/// holds no live workspace, so there is nothing left to release.
fn release_workspace(sandbox: Sandbox, run: run.RunId) -> Nil {
  let _ = exception.rescue(fn() { fabric_sandbox.release(sandbox, run) })
  Nil
}
