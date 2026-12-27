//// The Grind side: the extraction worker, its persistence codecs, and the
//// batch pipeline (start, submit, await, stop).

import extractor/clients.{type Clients}
import extractor/document
import extractor/document_job.{type DocumentJob}
import extractor/generated/document_job_codec
import extractor/invoice.{type Invoice}
import extractor/llm
import extractor/outcome
import extractor/store
import extractor/telemetry
import gleam/erlang/process
import gleam/list
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import grind
import grind/job
import grind/queue
import grind/worker
import http_gun
import json/blueprint/codec
import json/blueprint/value
import pog

pub type Extracted {
  Extracted(row_id: Int, invoice: Invoice)
}

pub type Worker =
  worker.Worker(DocumentJob, Extracted, outcome.JobError)

pub type Handle =
  job.JobHandle(DocumentJob, Extracted, outcome.JobError)

/// What one attempt needs. The worker closure captures it at definition.
pub type Env {
  Env(
    clients: Clients,
    model: fn(llm.Provider) -> llm.Model,
    limits: document.Limits,
  )
}

// Worker ------------------------------------------------------------------

/// The worker keeps a retryable failure as a typed `JobError` through its
/// error codec, so an exhausted retry reads back with the app's detail. The
/// result row is written on Grind's own pool, which `worker.connection`
/// hands to the handler.
pub fn define(env: Env, queue_name: String) -> Worker {
  worker.responding(
    "extractor.invoice",
    input: input_codec(),
    output: output_codec(),
    handle: fn(context, job) {
      case attempt(env, worker.connection(context), context, job) {
        Ok(extracted) -> worker.Succeeded(extracted)
        Error(failure) -> outcome.to_response(outcome.decide(failure))
      }
    },
  )
  |> worker.with_error_codec(error_codec())
  |> worker.with_queue(queue_name)
  |> worker.with_max_attempts(3)
  |> worker.with_retry_policy(fn(_error, attempt) {
    worker.RetryAfter(duration.milliseconds(200 * attempt))
  })
}

/// One attempt: fetch, extract, store.
pub fn attempt(
  env: Env,
  db: pog.Connection,
  context: worker.Context,
  job: DocumentJob,
) -> Result(Extracted, outcome.Failure) {
  let correlation = worker.correlation(context)
  let fetcher = http_gun.with_correlation(env.clients.fetcher, correlation)
  let llm_client = http_gun.with_correlation(env.clients.llm, correlation)
  use fetched <- result.try(
    document.fetch(fetcher, job.url, env.limits)
    |> result.map_error(outcome.FetchFailed),
  )
  use invoice <- result.try(
    llm.extract(
      llm_client,
      env.model(job.provider),
      job.document_id,
      fetched.text,
    )
    |> result.map_error(outcome.ExtractFailed),
  )
  use row_id <- result.try(
    store.save(db, job.document_id, llm.provider_name(job.provider), invoice)
    |> result.map_error(outcome.StoreFailed),
  )
  Ok(Extracted(row_id:, invoice:))
}

// Codecs ------------------------------------------------------------------

/// One Blueprint codec serves as the Grind codec, in place of a hand-written
/// gleam_json twin. A value the codec rejects fails `submit` with
/// `InvalidInput` instead of panicking. The text is what Grind stored, so it is
/// read without json_blueprint's limits for untrusted input.
fn grind_codec(blueprint: codec.Codec(a)) -> worker.Codec(a) {
  worker.json_codec(
    encode: fn(item) {
      codec.to_json(blueprint, item)
      |> result.map_error(codec.describe_encode_error)
    },
    decode: fn(text) {
      codec.decode_json_with_limits(blueprint, text, value.unlimited())
      |> result.map_error(codec.describe_decode_error)
    },
  )
}

/// The job payload's codec is generated: its shape is fixed at build time
/// and the worker holding it is copied into every job's process. Its specialized functions are
/// module references, so it copies at a fixed small size.
pub fn input_codec() -> worker.Codec(DocumentJob) {
  grind_codec(document_job_codec.document_job_codec())
}

/// The output and error codecs stay combinators: the invoice checks its date
/// and its total against the decoded lines, which the generator does not
/// express. See the codec practice guide:
/// https://github.com/gleam-dream/json_blueprint/blob/main/docs/CODEC-PRACTICE.md#choose-generated-codecs-or-combinators
pub fn output_codec() -> worker.Codec(Extracted) {
  grind_codec({
    use <- codec.record
    use row_id <- codec.field("row_id", codec.int(), get: fn(e) { e.row_id })
    use invoice <- codec.field("invoice", invoice.codec(), get: fn(e) {
      e.invoice
    })
    codec.build(fn(row) {
      Extracted(row_id: row_id(row), invoice: invoice(row))
    })
  })
}

pub fn error_codec() -> worker.Codec(outcome.JobError) {
  grind_codec({
    use <- codec.record
    use stage <- codec.field("stage", stage_codec(), get: fn(e) { e.stage })
    use detail <- codec.field("detail", codec.string(), get: fn(e) { e.detail })
    codec.build(fn(row) {
      outcome.Transient(stage: stage(row), detail: detail(row))
    })
  })
}

fn stage_codec() -> codec.Codec(outcome.Stage) {
  codec.string_enum([
    #("fetch", outcome.Fetch),
    #("extract", outcome.Extract),
    #("store", outcome.Store),
  ])
}

// Pipeline ----------------------------------------------------------------

pub type Pipeline {
  Pipeline(jobs: grind.Grind, worker: Worker)
}

/// Starts Grind on one pool of the app's own `pog.Config`, migrating its
/// schema before any consumer starts, and creates the app's table on the
/// same pool.
pub fn start(
  database_url: String,
  queue_name: String,
  env: Env,
) -> Result(Pipeline, String) {
  let name = process.new_name("extractor_jobs")
  let definition = define(env, queue_name)
  use pool <- result.try(
    pog.url_config(process.new_name("extractor_pool"), database_url)
    |> result.replace_error("invalid DATABASE_URL"),
  )
  let config =
    grind.new(pool |> pog.pool_size(8))
    |> grind.with_startup_migration
    |> grind.with_worker(definition)
    |> grind.with_queue(
      queue.new(queue_name)
      |> queue.with_poll_interval(duration.milliseconds(100))
      |> queue.with_concurrency(4),
    )
  use jobs <- result.try(
    grind.start(config, name) |> result.map_error(grind.describe_start_error),
  )
  use Nil <- result.try(
    store.migrate(grind.connection(jobs)) |> result.map_error(string.inspect),
  )
  Ok(Pipeline(jobs:, worker: definition))
}

pub fn connection(pipeline: Pipeline) -> pog.Connection {
  grind.connection(pipeline.jobs)
}

pub fn submit(pipeline: Pipeline, job: DocumentJob) -> Result(Handle, String) {
  job.new(pipeline.worker, job)
  |> job.with_correlation(telemetry.document_correlation(job.document_id))
  |> grind.submit(pipeline.jobs, _)
  |> result.map_error(grind.describe_submit_error)
  |> result.map(grind.handle)
}

pub type Finished =
  grind.Outcome(Extracted, outcome.JobError)

pub fn await(
  pipeline: Pipeline,
  handle: Handle,
  timeout: Duration,
) -> Result(Finished, String) {
  grind.await(pipeline.jobs, handle, within: timeout)
  |> result.map_error(grind.describe_read_error)
}

pub fn await_all(
  pipeline: Pipeline,
  handles: List(#(DocumentJob, Handle)),
  timeout: Duration,
) -> List(#(DocumentJob, Result(Finished, String))) {
  list.map(handles, fn(pair) { #(pair.0, await(pipeline, pair.1, timeout)) })
}

pub fn stop(pipeline: Pipeline) -> Nil {
  let _ = grind.stop(pipeline.jobs)
  Nil
}
