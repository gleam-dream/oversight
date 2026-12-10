# Give the research agent a Lua sandbox and a drafting sub-agent

<a id="adr-0054"></a>

Recorded on 2026-12-10. Extends the research application's package set
([ADR 0013](0013-demonstrate-history-invocation-with-existing-delivery.md#adr-0013))
and applies the release-tag form of
[ADR 0040](0040-pin-integration-packages-to-their-release-tags.md#adr-0040) to
`fabric_sandbox`.

## Decision

- Fabric 0.9.0 is on Hex, with `fabric_postgres-v0.8.0` and the first sandbox
  release, `fabric_sandbox-v0.1.0`, both of which require
  `fabric >= 0.9.0 and < 0.10.0`. The owner ruled that every application on
  Fabric moves to 0.9 and that the research application becomes the example of
  what 0.9 adds. The research application, the support desk, the tool hub and
  the archive-release experiment move to Fabric 0.9 and LLM Wire 0.4; the
  research application and the experiment take `fabric_postgres` from its 0.8.0
  tag.
- The research application adds `fabric_sandbox`, pinned by its release tag.
  The researcher gets the sandbox's `lua` tool, and its `search` and `read`
  reads are callable from the model and from Lua (`tool.callable_from(_,
tool.Both)`), so one model call can search, read every hit with `tools.all`
  and write notes to the run's workspace. Each read called from Lua passes the
  researcher's policy, so the library-only read gate holds for code too.
- The researcher delegates through `draft_section` to a `drafter` sub-agent
  that has only the `lua` tool and answers with text. The sandbox copies the
  parent's workspace, as its turn before the delegating turn left it, into the
  sub-agent's, so the drafter reads the notes the researcher wrote. The split
  follows the job: gathering needs the reads and the policy, drafting needs
  only the notes.
- The researcher has a model-managed view (`agent.with_view`, with the
  window `researcher.view_window` sets) and its own status line: the turn, the view's size and the run's
  tokens with the share of input the provider read from its cache. The line
  holds no times, so scripted requests stay the same from run to run. The demo
  prints the same token totals for a finished run.
- The sandbox and its persistence start under the node's supervisor before
  Grind, the trees first. `fabric_sandbox` 0.1.0 ships `persistence.none()` and
  `persistence.in_memory` only, so the node keeps workspaces in memory. The job
  releases the run's sub-agents' workspaces, then the run's own, when the run
  ends. A completed run whose record cannot be read releases nothing and the
  job snoozes, so a later delivery releases them. A cancelled run cannot be
  retried that way: Grind ends a job that answers anything under a pending
  cancellation as cancelled, without delivering it again. So the job records
  the cancellation on the research row first, then releases once,
  best-effort. If the run's record cannot be read then, the workspaces of the
  cancelled run stay in the sandbox, within its limits, until the node
  restarts.
- The payout desk moves to Fabric 0.9 and `fabric_postgres` 0.8.0 with
  `decisions_fabric-v0.5.0`, the first `decisions_fabric` release that accepts
  Fabric 0.9. That release requires decisions 0.7, so the payout desk also
  moves to decisions 0.7 and `decisions_postgres-v0.8.0`. Its code is
  unchanged: it takes and settles each try itself (`decisions.attempt`,
  `decisions.settle`) rather than through `decisions.work` or
  `decisions_postgres/trigger`, which are the APIs 0.7 changed. The clinic
  and moderation desks stay on decisions 0.6.

## Rationale and consequences

- A workspace survives the sandbox process but not the node. A run that Grind
  replays on another node, or after this node restarts, starts its next Lua
  call from an empty workspace, and the call's result says the tree is no
  longer retained. The crash tests kill a node during a model call, a read or a
  publication, which hold no workspace, so they are unchanged. A PostgreSQL
  persistence would be the application's own implementation of the sandbox's
  persistence port; the owner ruled out inventing one, so the gap is the
  library's to close.
- The in-memory persistence keeps every saved tree until the node stops, so a
  long-lived node's memory grows with every Lua call. The scripted workloads
  are small; a production node would need a bounded or durable persistence.
- Reads called from Lua are recorded only by version 11 records; with an
  earlier writer they answer `tool.Unavailable`. The application keeps
  Fabric's default writer, version 11, because no deployed 0.8 node reads its
  store. A rolling upgrade from 0.8 would write version 10 until every node runs
  0.9, and Lua's reads would be unavailable meanwhile.
- The scripted provider reports 96 of each reply's 120 input tokens as cached
  (OpenAI's `input_tokens_details.cached_tokens`), so the run's
  `cache_read_tokens` and the status line are exercised through LLM Wire's
  parser, not built by hand.
- The scripted provider picks a script by the topic marker in the first
  request message; the drafter's prompt carries `<topic>/draft`, so each
  sub-agent has its own script.
