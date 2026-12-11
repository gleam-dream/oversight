# research_agent

[![CI](https://github.com/gleam-dream/oversight/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/gleam-dream/oversight/actions/workflows/ci.yml)
[![Gleam](https://img.shields.io/badge/Gleam-FFAFF3?logo=gleam&logoColor=000000)](https://gleam.run/)

A research agent that resumes after a crash and publishes through a compensating
workflow. `start_research(topic)` records the request and enqueues a Grind job in one
transaction. The job runs a Fabric agent with `search` and `read` tools against scripted
HTTP APIs, Fabric checkpoints each turn in PostgreSQL, and a durable Saga then publishes
the article. The model chooses the URLs it reads, so the policy parses each one and admits
only the library's scheme, host and port with a path of plain segments under `/pages/`;
dot segments, encoded separators and look-alike prefixes are denied. A second recipe exercises Fabric history-aware invocation with
transactional turn admission and idempotent outcome incorporation.

The agent also has `fabric_sandbox`'s `lua` tool. Its Lua may call `search` and `read`
(`tools.search`, `tools.read`, `tools.all`), so one model call can read every page a
search finds and keep notes in the run's workspace; each of those reads passes the same
policy. A `draft_section` sub-agent starts from a copy of that workspace and drafts a
section from the notes. The agent manages its own view of the transcript
(`agent.with_view`), and a status line ends each request with the view's size and the
run's tokens, including the share the provider read from its prompt cache. The demo
prints the same token totals for a finished run.

Workspaces live in memory: the sandbox and its in-memory persistence run under the
node's supervisor, since `fabric_sandbox` ships no durable persistence. A run resumed on
another node, or after this node restarts, starts its next Lua call from an empty
workspace, and the call's result says so. The in-memory persistence keeps every saved
tree until the node stops. The job releases a run's workspaces, and its sub-agents',
when the run ends. Reads called from Lua need Fabric's version 11 records or later, and
the status line is recorded as sent only from version 12, which the store writes by default.

Every external service runs on one loopback mist server in `src/research_agent/services.gleam`:
a search API, the pages, a publisher and a scripted OpenAI Responses provider. The
provider reports 96 of each reply's 120 input tokens as read from its cache.

## Run

From this directory, inside the Oversight shell:

```sh
../scripts/with-postgres.sh gleam test
../scripts/with-postgres.sh gleam run
```

The history recipe lives in `test/history_delivery.gleam` and runs with the same
command. The crash tests start a second BEAM VM with OTP's `peer` module and kill it
with `SIGKILL` mid-model call, mid-tool, or after a publisher mutation before its reply.
A node in the test VM then reruns the job after its lease expires.

The [composition contract](../../docs/design/design-layer.pdf)
describes the integrations and evidence. [ADR 0013](../../docs/adr/0013-demonstrate-history-invocation-with-existing-delivery.md),
[ADR 0024](../../docs/adr/0024-fail-closed-on-earlier-publication-checkpoints.md)
and [ADR 0055](../../docs/adr/0055-give-the-research-agent-a-lua-sandbox-and-a-drafting-sub-agent.md)
record the decisions.
