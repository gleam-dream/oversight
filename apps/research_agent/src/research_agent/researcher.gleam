//// The Fabric agent: two read-only tools over http_gun (`search`, `read`),
//// the sandbox's `lua` tool, which may call both from code, a drafting
//// sub-agent, one policy, a model-managed view with its status line, and
//// the llm_wire model on the app's LLM client.

import fabric/agent.{type Agent}
import fabric/llm
import fabric/model
import fabric/policy
import fabric/run
import fabric/tool
import fabric/view
import fabric_sandbox.{type Sandbox}
import gleam/http
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import gleam/uri
import http_gun
import json/blueprint/codec
import llm_wire
import llm_wire/openai
import research_agent/domain.{
  type Answer, type Page, type PageRequest, type SearchQuery, type SearchResults,
  type Section, Page,
}
import research_agent/remote
import sinal/correlation.{type Correlation}

/// The live context of every run. Fabric never stores it: `start`, `open` and
/// `recover` each take it again. It holds no run's identity: each tool call
/// joins its run by `tool.Call.correlation`.
pub type Context {
  Context(http: http_gun.Client)
}

/// The tools' HTTP client for one correlation, the run's.
fn client(context: Context, correlation: Correlation) -> http_gun.Client {
  http_gun.with_correlation(context.http, correlation)
}

/// Where the tools and the provider live.
pub type Endpoints {
  Endpoints(search: String, pages: String, llm: String)
}

pub fn search_definition() -> tool.Definition(SearchQuery, SearchResults) {
  tool.define(
    "search",
    "Search the research library.",
    domain.search_query_codec(),
    domain.search_results_codec(),
  )
}

pub fn read_definition() -> tool.Definition(PageRequest, Page) {
  tool.define(
    "read",
    "Read one page from the research library.",
    domain.page_request_codec(),
    domain.page_codec(),
  )
}

/// The drafting sub-agent, declared to the researcher as a tool. Its output
/// is the sub-agent's answer, the section's text.
pub fn draft_definition() -> tool.Definition(Section, String) {
  tool.define(
    "draft_section",
    "Hands the notes in your workspace to a writer who drafts one section and returns it. The writer sees the workspace as your previous turn left it: write the notes first, then call this in a later turn.",
    domain.section_codec(),
    codec.string(),
  )
}

/// The input tokens the view may carry, tool declarations included. The
/// scripted conversations stay far below it.
pub const view_window = 32_000

pub fn search(
  endpoints: Endpoints,
  http: http_gun.Client,
  query: SearchQuery,
) -> Result(SearchResults, remote.Failure) {
  let url = endpoints.search <> "?q=" <> uri.percent_encode(query.query)
  use body <- result.try(
    remote.call(http, http.Get, url, [], "")
    |> remote.expect([200]),
  )
  codec.decode_json(domain.search_results_codec(), body)
  |> result.map_error(fn(e) {
    remote.Status(200, codec.describe_decode_error(e))
  })
}

pub fn read(
  http: http_gun.Client,
  request: PageRequest,
) -> Result(Page, remote.Failure) {
  remote.call(http, http.Get, request.url, [], "")
  |> remote.expect([200])
  |> result.map(fn(text) { Page(request.url, text) })
}

/// Both tools only read, so every failure is definite: the model sees this
/// text and may try again. Nothing is ever uncertain from these handlers.
fn explain(failure: remote.Failure) -> String {
  case failure {
    remote.Status(503, _) -> "the search service is unavailable (HTTP 503)"
    other -> remote.describe(other)
  }
}

/// Reads may only go to the research library.
pub fn gate(endpoints: Endpoints) -> policy.Policy(Context) {
  fn(_context: Context, action: policy.Action) {
    use page <- result.try(tool.input(read_definition(), action))
    case page {
      Some(page) ->
        case in_library(endpoints, page.url) {
          True -> Ok(policy.Allow)
          False -> Ok(policy.Deny("only the research library may be read"))
        }
      _ -> Ok(policy.Allow)
    }
  }
}

/// Whether `url` names a page under the library. A string prefix is not
/// enough: the server resolves `..` and may decode `%2e` or `%2f`, so
/// `/pages/../drafts/x` starts with the library's text and reads a draft.
/// Both URLs are parsed; scheme, host and port must be equal, the URL may
/// carry no user info, query or fragment, and its path must be the
/// library's segments followed by at least one plain segment. A segment is
/// plain when it is not empty and, once percent-decoded, is not `.` or `..`
/// and holds no `/` or `\`.
pub fn in_library(endpoints: Endpoints, url: String) -> Bool {
  case uri.parse(endpoints.pages), uri.parse(url) {
    Ok(library), Ok(page) ->
      library.scheme == page.scheme
      && library.host == page.host
      && library.port == page.port
      && page.userinfo == None
      && page.query == None
      && page.fragment == None
      && under(segments(library.path), segments(page.path))
    _, _ -> False
  }
}

fn segments(path: String) -> List(String) {
  case string.split(path, "/") {
    ["", ..rest] -> rest
    other -> other
  }
}

fn under(library: List(String), page: List(String)) -> Bool {
  let library = list.filter(library, fn(segment) { segment != "" })
  case list.length(page) > list.length(library) {
    False -> False
    True ->
      list.take(page, list.length(library)) == library
      && list.all(list.drop(page, list.length(library)), plain)
  }
}

fn plain(segment: String) -> Bool {
  case uri.percent_decode(segment) {
    Error(Nil) -> False
    Ok(decoded) ->
      decoded != ""
      && decoded != "."
      && decoded != ".."
      && !string.contains(decoded, "/")
      && !string.contains(decoded, "\\")
  }
}

pub fn build(
  llm_client: http_gun.Client,
  endpoints: Endpoints,
  sandbox: Sandbox,
) -> Result(Agent(Context, Answer), List(agent.ConfigError)) {
  let model = model(llm_client, endpoints)
  // A sub-agent made with `agent.build` is built once, here, and captured.
  use drafter <- result.try(drafter(model, sandbox))
  use <- agent.build
  // Both tools only read (`tool.read`): one run reads one library, so a
  // repeated search or page is answered from the run record, and a crash
  // may start a read again instead of suspending the run on an uncertain
  // effect. Being reads, the model may call them and so may the Lua the
  // `lua` tool runs (`tool.Both`): `tools.search{..}`, `tools.read{..}` and
  // `tools.all{..}`. Each call from Lua passes the same policy and is
  // recorded as an action nested under the `lua` call.
  let reads = [
    tool.read(search_definition(), fn(context, call, query) {
      search(endpoints, client(context, call.correlation), query)
      |> result.map_error(explain)
    }),
    tool.read(read_definition(), fn(context, call, page) {
      read(client(context, call.correlation), page)
      |> result.map_error(explain)
    }),
  ]
  let tools = [
    fabric_sandbox.tool(sandbox),
    ..list.map(reads, tool.callable_from(_, tool.Both))
  ]
  agent.new("researcher", model, tools, gate(endpoints))
  |> agent.with_system_prompt(domain.system_prompt())
  |> agent.with_answer(domain.answer_codec())
  |> agent.with_max_turns(8)
  |> agent.with_model_retry_delay(duration.milliseconds(50))
  |> agent.with_view(view_window)
  |> agent.with_status_line(status_line)
  |> agent.with_sub_agent(
    draft_definition(),
    to: drafter,
    prompt: domain.section_prompt,
  )
}

/// The drafting sub-agent: the `lua` tool alone, over its copy of the
/// parent's workspace, and a plain text answer.
fn drafter(
  model: model.Model,
  sandbox: Sandbox,
) -> Result(Agent(Context, String), List(agent.ConfigError)) {
  use <- agent.build
  agent.new(
    "drafter",
    model,
    [fabric_sandbox.tool(sandbox)],
    policy.always_allow(),
  )
  |> agent.with_system_prompt(domain.drafter_system_prompt())
  |> agent.with_max_turns(4)
  |> agent.with_model_retry_delay(duration.milliseconds(50))
}

fn model(llm_client: http_gun.Client, endpoints: Endpoints) -> model.Model {
  let settings =
    openai.new("sk-scripted")
    |> openai.config
    |> llm_wire.with_endpoint(endpoints.llm)
  llm.model(llm_client, settings, "gpt-scripted")
}

/// The line that ends each of the researcher's requests: its turn, the
/// view's size against its window, and its token totals with the share of
/// the input the provider read from its prompt cache. It holds no times,
/// so a run's requests are the same each time it is played.
pub fn status_line(meter: view.Meter) -> String {
  "[status] turn "
  <> int.to_string(meter.turn)
  <> " · view ≈"
  <> view.tokens(meter.view_tokens)
  <> " of "
  <> view.tokens(meter.window)
  <> " tokens · "
  <> describe_usage(meter.usage)
}

/// Token totals as the app reports them: `in 360 (80% cached) out 120`.
/// The cached share is the part of the input the provider read from its
/// prompt cache, a whole percent rounded down, left out when none was
/// reported.
pub fn describe_usage(usage: run.TokenUsage) -> String {
  let cached = case usage.cache_read_tokens, usage.input_tokens {
    Some(read), input if input > 0 ->
      " (" <> int.to_string(read * 100 / input) <> "% cached)"
    _, _ -> ""
  }
  "in "
  <> int.to_string(usage.input_tokens)
  <> cached
  <> " out "
  <> int.to_string(usage.output_tokens)
}

/// A run's conversation: its transcript without the status lines that
/// ended its requests. Fabric records each line as sent, so a transcript
/// holds one per answered request beside the model's messages and the
/// tool results.
pub fn conversation(transcript: List(model.Message)) -> List(model.Message) {
  list.filter(transcript, fn(message) {
    case message {
      model.StatusLine(_) -> False
      _ -> True
    }
  })
}
