#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Authority Outside the Model: Bounded Agents and Durable Control with Fabric",
  short-title: "Authority Outside the Model")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 18mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · Fabric", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 122mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 40pt, fill: paper)[Authority Outside\ the Model]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Bounded agents, durable control graphs\ and the meaning of interrupted work]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Loops · Tools · Policy · Approval · Fences · Recovery", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on LLM agents", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 26pt, fill: navy)[Authority Outside the Model]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      What an agent is, what it may do,\ and what remains true after a crash]
    #v(10mm)
    #box(width: 64mm, mini-loop())
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam against Fabric 0.8.0, typeset with Rust syntax highlighting. Fabric facts are cited to its README, design and decision records.])
]

// ═════════════════════════════════════════════════════════════
//  CONTENTS
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt)
  #v(6mm)
  #label-text("Contents", fill: gold, size: 6.8pt, tracking: 0.32em)
  #v(3mm)
  #line(length: 16mm, stroke: 1.2pt + gold)
  #v(4mm)
  #outline(title: none, depth: 2)
]

#pagebreak(to: "odd")
#counter(page).update(1)

// ═════════════════════════════════════════════════════════════
= The Agent Loop
// ═════════════════════════════════════════════════════════════

#opening[A language model maps text to text. It cannot look anything up, change anything in the world, or check its work against reality. An _agent_ is the arrangement in which a program lets the model propose actions, carries them out, and shows the model what happened, round after round, until the model says it is done. The arrangement is easy to describe and easy to build badly. This chapter describes the loop and where it came from; the rest of the booklet is about what has to be built around it.]

== From Reasoning Traces to Tool Calls

In 2022 the MRKL proposal described a modular architecture in which neural models are complemented by discrete knowledge and reasoning modules.#src(12) The same year, the ReAct paper had a model generate reasoning traces and task-specific actions in an _interleaved_ manner: the reasoning plans and revises, the actions query an external source, and what comes back feeds the next round of reasoning.#src(11) Toolformer followed in early 2023 with a model that learned, self-supervised, which API to call, when, and with what arguments.#src(13)

Providers then moved the pattern into their APIs. OpenAI added function calling to its Chat Completions API on 13 June 2023.#src(14) Anthropic's API has the same shape: tools are declared with a name, a description and an `input_schema` in JSON Schema; a reply that wants tools stops with `stop_reason: "tool_use"` and carries `tool_use` blocks, each with an `id`; the application answers with `tool_result` blocks naming the `tool_use_id` they answer.#src(16) One reply may request several tools, and all their results go back together.#src(17)

#fig(fig-loop(), caption: [The loop. The transcript grows by one assistant message and one batch of tool results per turn, until a reply is a final answer. The right-hand column lists what the loop itself does not supply.])

This protocol fixes the outer shape of every agent runtime. A _turn_ is one model call. A reply is either a final answer or a batch of calls, each with an id unique within the reply, and every call needs a result before the model is asked again. Anthropic's guidance draws the useful line: a _workflow_ runs models and tools along predefined code paths, while an _agent_ lets the model direct its own process and tool use; agents usually stop when the task is done, it is common to add a maximum number of iterations, and their autonomy brings higher cost and compounding errors.#src(18)

== What the Loop Leaves Open

Written as a `while` loop around an HTTP client, an agent is a few dozen lines. Those lines leave the hard questions open. How long may it run? What may it do, for this user, now? When a tool times out, what does the model read? What survives a crash between turns? And when a person must approve a call, how does the loop wait for days without holding a process open?

Fabric is a Gleam library for Erlang/OTP that answers these questions for two kinds of execution: bounded LLM agents and durable conditional graphs. Typed tools and application policy govern effects, and recorded outcomes support approval and recovery; applications provide the models, the domain operations, authorization and resource supervision.#src(1) Its design states the governing principle as _keep authority at the owner_: Fabric owns execution and its durable records, the application owns domain state, authorization and the truthful classification of effects.#src(2)

Inside, Fabric separates a pure _controller_ from a thin OTP _runner_. The controller takes the current state and one event — a model reply, a tool report, an answer, a cancellation — and returns the next state with the effects to perform. The runner writes the new state to the store first and only then performs the effects.#src(2) Everything later in this booklet rests on that ordering.

#keyidea[An agent is a loop the model steers. Everything that makes it safe to run — limits, permission, evidence, recovery — has to live in code around the model, because the model's output is only ever a proposal.]

// ═════════════════════════════════════════════════════════════
= Tools and Bounds
// ═════════════════════════════════════════════════════════════

#opening[A tool is where model text becomes action. Two things cross that boundary, the arguments the model wrote and the result the application returns, and both are usually trusted more than they deserve. A runtime must also make the loop end. This chapter treats both edges of the loop: what a tool call may claim, and how a runtime bounds the model's appetite for more turns.]

== Schemas Are Advice; Decoding Is the Check

Anthropic's API and the Model Context Protocol both describe a tool's input with JSON Schema,#src(16, 20) the vocabulary standardised in the 2020-12 specification.#src(19) A schema in a declaration tells the model what to write; it does not guarantee what arrives. Providers narrow the gap with _constrained decoding_: OpenAI's Structured Outputs restrict generation so output matches a supplied schema in `strict` mode, but only for a subset of JSON Schema, and a refusal or a token limit can still produce output that does not conform.#src(15)

Fabric derives the declaration and the check from one value. A tool's definition holds codecs for its input and output; the input codec yields both the JSON Schema the model is told and the decoder that checks what the model sends, and the final answer is validated with its own codec after tool use, even when the provider claims compliance.#src(9, 2) Invalid arguments become a visible refusal the model can correct; an invalid answer earns a corrective turn, and otherwise ends the run without ever posing as a business value.#src(2)

== A Tool Must Say What Its Failures Mean

The decisive part of a tool that can change something is not its handler but its _classifier_. Every typed error the handler can return must be mapped to one of two meanings: `Explain`, a definite failure the model reads and can work around, or `Uncertain`, an effect that may have happened, which stops the run before its next turn until someone establishes the truth. There is no default, because a timeout after a request was sent must not look like a clean failure the model could simply retry.#src(9) A crash, a lost task or a body that overruns its timeout is treated as uncertain too.#src(2)

#codefile("a tool that classifies its own failures")[
```rust
tool.define("reserve", "Hold a book for the member.",
  reservation_codec(), hold_codec())
|> tool.bind(
  fn(library, call, reservation: Reservation) {
    hold(library, reservation.isbn, tool.idempotency_key(call))
  },
  fn(error) {
    case error {
      NotOnShelf -> tool.Explain("the book is not on the shelf")
      GatewayTimeout -> tool.Uncertain("the hold may exist")
    }
  },
)
```
]

#fig(fig-classify(), caption: [Four ways a tool body can end. Only the first two reach the model as ordinary results; the last two stop the run until evidence arrives.])

A tool that changes nothing is declared a _read_ instead, and its failure is always a definite message, because its body leaves no effect to be uncertain about. A read is held to one more rule: one run reads one world. Within a run, a call whose arguments decode to the same value as an earlier successful call of that read gets the recorded result, and the body does not run; identical calls in one model turn share one run of the body. The policy still decides every call, a failed read is not remembered, and a sub-agent's run keeps its own reads.#src(9, 2) What an agent read can then be replayed exactly from its record, and a recovered run answers a repeated read as the run before it would have.#src(2) A tool that must see its source again on every call, such as one that polls a job's status, is not declared a read.#src(1)

== Bounding the Loop

Every agent framework has a step limit. LangGraph counts super-steps and raises `GraphRecursionError` at its recursion limit, 10,007 by default in current versions.#src(21) The OpenAI Agents SDK counts turns with `max_turns` and raises `MaxTurnsExceeded`.#src(22) Fabric bounds model attempts (eight by default), each model call, each tool body, the number of tool bodies running at once, result size, and, when asked, tokens.#src(2) Two of its choices teach something general.

First, *unreported usage is not zero*. Token budgets are opt-in, and if a provider does not report usage for a run with a token limit, the run cannot be admitted to another turn rather than counting the missing value as nothing. A tool request without usage ends the run as unverifiable; an answer that fails its check cannot be sent back for correction and ends invalid; a valid final answer still completes the run. A reply that reports a negative token count is refused before it is applied and ends the run as a model failure.#src(2)

Second, *the last turn needs its own rule*. If the model requests a tool on its final permitted turn, the tool's result can never be shown to the model. A runtime that runs it anyway performs an effect nobody reads. Fabric's oracle comparison against BeamWeaver, an Elixir agent library,#src(48) captured exactly this case: with a limit of two model calls, BeamWeaver ran the final tool, and Fabric deliberately refuses it.#src(8) The rule is general: admission refuses a tool whose result cannot reach another permitted turn.#src(2)

#fig(fig-turn-limit(), caption: [The same looping agent under a limit of two model calls. Running the last requested tool performs an effect whose result no turn can read; Fabric refuses the call and ends the run at the limit.])

A bound, then, is not only a number; it is a statement about the work in flight when the number is reached. Fabric is also explicit about the bound it lacks: per-call timeouts do not add up to a whole-run deadline, which remains unbuilt.#src(2)

// ═════════════════════════════════════════════════════════════
= Policy, Approval and Authority
// ═════════════════════════════════════════════════════════════

#opening[A tool declaration answers "can the model ask for this?". Policy answers "may this call, with these arguments, happen now, for this user?". The two are often conflated. This chapter separates them, follows the hardest branch of policy — asking a person — and explains why, in the presence of prompt injection, the decision must come from somewhere the model cannot reach. It ends with Fabric's most distinctive policy decision: handing a call to someone else entirely.]

== A Gate Before Every Effect

In Fabric a policy is a plain function of the application's live context and one action: the run, where the call came from, what it calls, and its arguments already decoded and validated. It returns one of four decisions: allow, deny with a reason the model reads, require an approval, or hand the call over. A policy that errors or times out fails closed: nothing is allowed by default.#src(10)

#fig(fig-gate(), caption: [The gate. Arguments are decoded before the policy sees them, each decision has a defined consequence, and a policy failure is never read as permission.])

#codefile("a policy over typed arguments")[
```rust
fn policy(user: User, action: policy.Action) {
  use refund <- result.try(tool.input(refund_definition, action))
  case refund {
    Some(Refund(amount:)) if amount > 10_000 ->
      Ok(policy.HandOver("large refunds are decided by finance"))
    Some(Refund(amount:)) if amount > 100 ->
      Ok(policy.RequireApproval(run.Requirement("manager", 1)))
    _ -> Ok(policy.Allow)
  }
}
```
]

A denial is not an error: the model reads the reason and continues, so a run can _complete_ with a denied action inside it. A completed run means only that the model produced an accepted answer; for an external effect the application consults its own authoritative record.#src(2)

== Human Approval and What Makes an Answer Valid

Other runtimes implement approval as an interruption. In LangGraph a node calls `interrupt()`, the graph pauses under a checkpointer, and `Command(resume=...)` resumes it; on resume the runtime restarts the whole node from its beginning.#src(23) The OpenAI Agents SDK marks a tool `needs_approval`, pauses the run with interruptions, and resumes from saved state after approve or reject.#src(24) The Model Context Protocol asks that there always be a human able to deny tool invocations.#src(20)

These designs agree on pausing; they say less about what makes an answer _valid_. Fabric's oracle work found concrete hazards in its reference implementation: stale and duplicate resumes were accepted, two concurrent resumes ran the tool twice, and an invalid resume consumed the pending pause.#src(8) Fabric's rule is that an approval applies to the exact current action.#src(2) Three ideas make that precise:

- *An answer names one question.* A request is identified by its run, its action, its requirement and a revision. Wrong, stale, duplicate and late answers are distinct refusals that leave the question answerable, and because answers commit through the store's compare-and-set, of eight concurrent answers exactly one wins.#src(8)
- *The decision is made again at the moment of use.* Approving re-runs the policy with the context current at that moment; a current denial wins, and a changed requirement issues a new question.#src(2) This is the remedy for time-of-check to time-of-use, in which the state a check examined changes before the result is used.#src(47)
- *The proof is bound to the request.* A reviewer's credential is verified once into a short-lived proof that answers one request and no other.#src(2) Fabric adopted this after review found that a proof checked only against a requirement name let a manager of one tenant answer another tenant's request#src(7) — Norm Hardy's _confused deputy_, after his 1988 example of a compiler that used its own authority to write a billing file on behalf of a user who had none.#src(45)

A waiting approval is data: the run suspends as a stored record and holds no process.#src(10) It carries an absolute expiry, and for an agent an expired approval is a rejection the model reads and responds to.#src(2) That last fact matters below.

== Prompt Injection: Why the Model Cannot Decide

Simon Willison named prompt injection in 2022, by analogy with SQL injection: trusted instructions and untrusted input concatenated into one string let the input override the instructions.#src(37) Days later he argued that detecting it with another model cannot give the certainty security needs.#src(38) Greshake and colleagues then described _indirect_ injection, in which instructions are planted in data the application retrieves, blurring the line between data and instructions.#src(39) OWASP ranks prompt injection first among LLM application risks and lists _excessive agency_ — too much functionality, permission or autonomy — separately.#src(40, 41) Willison's "lethal trifecta" names the dangerous combination: private data, untrusted content, and a way to communicate externally.#src(44)

The defences that hold up contain rather than detect. The Dual LLM pattern gives tools only to a model that never sees untrusted text, and untrusted text only to a model with no tools.#src(42) CaMeL extends it with capabilities attached to every value and policies enforced by an interpreter, solving 77% of AgentDojo tasks with provable security against 84% undefended.#src(43) Both echo Saltzer and Schroeder's 1975 principles of complete mediation, fail-safe defaults and least privilege.#src(46)

Fabric does not track provenance through the model the way CaMeL does. What it guarantees is the structural precondition such defences need: the model's output is only a proposal, and every proposal meets authority the model cannot reach. A declaration is not permission; the policy sees decoded arguments and live context that is never stored in the run; imported history grants no authority to execute; in a graph, a model chooses among declared routes and cannot install code.#src(2) Even the run's own record is treated with care: because records are unsigned, recovery re-runs the policy for queued work rather than trusting a stored decision.#src(5)

#fig(fig-authority(), caption: [Two planes. Everything the model reads may be adversarial. Everything that decides is held by the application and Fabric, is never placed in the transcript, and is consulted for every proposed call.])

== Handing a Call Over

Some calls are not the agent's to decide at all. A large refund belongs to finance, possibly days later, in another system. Before Fabric had a word for this, applications had two workarounds and both failed. Parking the run on an approval nobody would give ends in expiry, which the model reads as a rejection, so it takes another turn and may tell the customer something the record contradicts. Filing the call from inside a tool body lets the run continue at once, and makes the filing itself an effect whose result can be lost.#src(6)

Fabric's answer is a policy decision, _handover_. The call never runs, no model turn follows, and the run ends naming the call and its arguments as its outcome. A handover decided when the model's reply is admitted ends the run at once, in the same commit that admitted the reply, and the reply's other calls that had not started are withdrawn. A handover decided later, when an approval is rechecked, first stops the batch's work in flight as a cancellation does, so a running sibling body can become an uncertain effect, and the run ends once the batch has stopped. Either way any pending approval of the run is voided, so nothing is left to expire.#src(6) A handover needs record version 10, the store's default: a store still writing an earlier version during a rolling upgrade cannot hold one, so the run fails with `PolicyFailed` instead, the action still never runs, and there is no handover history to continue from.#src(6, 2) A policy decision suits this because it is known before any effect and is one commit; a tool outcome would come too late, after the body had already been reached.#src(6)

The application files the call keyed by the action's identity. When the other system has decided, the application starts a fresh follow-on run under an id of its own, with input built from the world as it is then and the decision in it. The follow-on run does not reuse what the handed-over run read: a decision can take days, and an address that changed overnight would otherwise be told from the old read. It loses the earlier run's reasoning; the decision and the application's own record of the call carry what it needs.#src(1, 2) For a short wait, in which nothing the run read can have changed, Fabric can instead reconstruct the conversation with the decision in place of the call's result, and a new run continues from it as though the call had returned. A sibling that a later handover left uncertain, or that faulted while the batch stopped, has no result to give the model. An uncertain tool call is reconciled first; a faulted call, or a sub-agent delegation, even one later settled from its child's saved outcome, keeps that conversation from being built at all.#src(6, 1)

#fig(fig-handover(), caption: [Three ways to keep a call from the agent. Parking lets the model speak after expiry; filing in a body makes the filing an uncertain effect; a handover ends the run in one commit, and a fresh follow-on run starts once the decision is recorded.])

#keyidea(title: "Novel in Fabric")[A handover ends an agent run at a call that belongs to someone else, with no body, no further turn and no approval left to expire, and leaves a record of the call from which a fresh run starts once the decision is made.]

// ═════════════════════════════════════════════════════════════
= Graphs and State Machines
// ═════════════════════════════════════════════════════════════

#opening[Not every LLM application should be an agent. When the steps are known — draft, review, revise, publish — the right structure is a workflow, and the right formalism for a workflow with branches and loops is a state machine whose transitions some nodes decide with a model. This chapter places Fabric's graphs among the alternatives and explains the idea that distinguishes them: a decision, once committed, is a fact.]

== From Statecharts to Super-Steps

Explicit state machines long predate language models; David Harel's statecharts of 1987 were a visual formalism for complex reactive systems.#src(27) LangGraph runs LLM graphs with message passing in the style of Google's Pregel, advancing in discrete super-steps;#src(21, 26) a checkpointer saves a snapshot of graph state at each super-step, organised into threads, which supports human pauses, time travel and fault-tolerant execution.#src(25)

Fabric's graph model is narrower by choice. A graph has typed application state, nodes that each bind one typed operation, and for each node a declared set of destinations. Two pure functions connect a node to the state: _select_ projects the state into the operation's input, and _accept_ combines the state with the operation's typed output into a command, continue to a named node or finish with an answer.#src(2) Cycles are allowed and counted. Shared channels and time travel are deliberately outside the contract.#src(2) A model inside such a graph supplies a typed judgement — an enum, a list — and the graph's declared routes decide what that judgement can lead to.

#fig(fig-graph(), caption: [A writing graph. Each edge is a destination its node declared; a model in the review node chooses among them, and "revise" visits the draft node again as a new activation.])

== The Receipt: a Decision That Does Not Change

Each visit to a node is an _activation_, and its result is committed as a _receipt_: input, output, resulting state and chosen route, written in one atomic step together with the next activation before any successor runs.#src(2) Fabric's vocabulary defines the receipt as fixing a past decision independently of later inference.#src(3)

#fig(fig-receipt(), caption: [Receipts are the graph's history. Each activation commits its result and route with the next activation, so the route is fixed before the next node acts.])

The consequence shows on restart. If the runtime comes back with a model that would now answer differently, recovery follows the retained route; the earlier decision is not recomputed.#src(2) Compare LangGraph's resume, which re-executes the interrupted node from its beginning:#src(23) when nodes call models, re-execution is re-inference, and re-inference can disagree with a decision already acted on.

== Why Fabric Keeps Agents Out of Graphs

It is tempting to express an agent as a two-node graph, model and tools. Fabric tried and kept a separate agent controller instead. The graph version handled ordinary round trips but failed one test: after tool A finished and tool B started, the agent controller kept A's result and was uncertain only about B, while the graph, whose node was the whole batch, could only block the whole batch and lost A.#src(4) The two controllers share everything underneath — stores, fencing, supervision, budgets — and an agent can run inside a graph as a child node with its own record.#src(4)

#fig(fig-agent-as-graph(), caption: [Why agents keep their own controller. With one record per call, recovery reuses A and asks only about B; a graph whose node is the whole batch has nothing finer than "the batch is uncertain".])

== Choosing Between Them

Anthropic's distinction between workflows, which follow predefined code paths, and agents, which direct their own process, is the practical test.#src(18) It sorts the two shapes in use. A support assistant, a research helper or a coding agent cannot know its steps ahead of time, so its control flow belongs to the model, and the runtime's job is to bound it and to gate each call. A publishing pipeline, a claims review or a document approval knows its stages; the model judges inside a stage, and the application wants every route to be a declared, auditable edge. Fabric's design walkthrough is of the second kind: a writing graph whose generation and review receipts survive a restart, whose publication waits for an authenticated approval, and whose publish step is fenced like any tool.#src(2)

The two compose. A graph node can run an agent as a child with its own record, so an open-ended step — "research this claim" — sits inside a protocol whose other steps are fixed. One family of runs then shares a single budget for work, children and depth, whichever shape each member has.#src(2)

// ═════════════════════════════════════════════════════════════
= Durable Execution
// ═════════════════════════════════════════════════════════════

#opening[An agent run can last seconds or weeks. Over weeks, processes die and nodes are redeployed, and the run must outlive them. "Durable execution" is the industry's name for programs that survive this. This chapter compares the two ways of achieving it, describes the algorithms that decide who may write a run and who drives it, and sketches how such a system is deployed.]

== Replay or Record

The best-known systems work by _replay_. Temporal restores a workflow by replaying its event history, so workflow code must be deterministic; side effects live in activities, which are retried and should be idempotent.#src(28, 29) Azure Durable Functions use event sourcing the same way,#src(30) and Restate journals each step and replays the journal.#src(31)

Replay suits deterministic code. A language model is not deterministic, and in an agent the model chooses the control flow, so replaying an agent means either asking the model again and hoping, or journaling every reply — at which point what remains to replay is only the loop. Fabric keeps a _record_ instead: a run is a durable document under a caller-chosen id holding its transcript, its action outcomes and the usage and duration of each model reply, or its graph state and receipts. Recovery re-executes nothing with a committed result; it continues from the first piece of work without one.#src(2) An idle run — waiting for an approval, a signal or a child — is just that record, with no process behind it.#src(2)

== Revisions, Leases and Fencing

Two questions must be answered separately: whether a given write may commit, and which node should be driving a run at all.

*Compare-and-set* answers the first. Each write names the revision it expects and succeeds only if that revision is current, so of two concurrent writers at one revision exactly one wins, across processes and machines.#src(2) The subtle case is a write whose acknowledgement is lost. Fabric encodes each logical write once, retries with exactly those bytes, and on a conflict at the next revision reads the record back: finding its own bytes there confirms its own write, whereas equivalent state from another writer would not.#src(2) Until a transition is confirmed, none of its effects is released.#src(2)

*Leases* answer the second. A lease is a grant with a timeout; Gray and Cheriton named the idea in 1989,#src(32) and as Kleppmann puts it, a lock with a timeout is a lease.#src(33) A node renews its runners' leases while it lives; if it dies, the lease expires on the database's clock and another node's _sweeper_ claims the run.#src(2) Kleppmann's warning applies: a holder paused by garbage collection can wake after its lease expired and act anyway, so storage must reject writes carrying an older _fencing token_.#src(33) Fabric's version is the _incarnation_, a generation number raised on every takeover, so a report from an older incarnation has no authority over current work.#src(3)

#fig(fig-lease(), caption: [A lease outlives its holder by design. Node A is lost at 22 s; the lease runs out on the database's clock; node B's sweeper claims the run as a new incarnation, and anything the old owner sends later is refused.])

== A Typical Deployment

An application using Fabric starts an HTTP client, a database pool and its approval verifier, then a supervised store and sweeper, and only then admits requests.#src(2) Requests start or reopen runs by stable id, so a retried request finds the run it began.#src(1) Approval requests reach a review interface and come back with a person's credential. Fabric ships an in-memory store for tests, a directory store for one host, and a backend port; production durability comes from a PostgreSQL adapter that holds records, revisions and leases, and the directory store does not promise durability across power loss.#src(1, 2) The adapter is released separately:#src(1) `fabric_postgres-v0.7.0` requires Fabric 0.8, and `fabric_postgres-v0.6.0` remains the adapter for Fabric 0.7.#src(49) Fabric 0.9 moved with `fabric_postgres-v0.8.0`, which changes no adapter API and no table; 0.9 writes record version 11, which a 0.8 node cannot read, so a fleet upgraded node by node keeps writing version 10 until every node runs 0.9.#src(50) Fabric 0.10 moved with `fabric_postgres-v0.9.0`, which again changes no adapter API and no table; 0.10 writes record version 12, which a 0.9 node cannot read, so such a fleet keeps writing version 11 until every node runs 0.10.#src(51) Fabric 0.11 moved with `fabric_postgres-v0.10.0`, which changes no adapter API and no table; 0.11 writes the same record versions as 0.10, so stored runs need no migration.#src(52)

#fig(fig-deploy(), caption: [A typical deployment. Every node runs the same application; the database is the only shared authority. A run is driven by whichever node holds its lease, and an idle run is driven by none.])

What goes wrong in production is mostly visible in the record. The design's operating guidance lists the signals worth alerting on: work that needs a runner but has no live lease, a growing backlog of expired leases, runs waiting on approvals or on unresolved effects, and records whose metadata cannot be read — which never count as "no work".#src(2) A finished run is not necessarily safe to delete: a family of runs may be pruned only when it has no unresolved effects, because ended does not mean settled.#src(2)

// ═════════════════════════════════════════════════════════════
= Effects and Uncertainty
// ═════════════════════════════════════════════════════════════

#opening[A durable record can say exactly what Fabric decided. It cannot say what happened in a bank or a mail server after a request left the process. Most runtimes cover that gap with retries. Fabric's central idea is to make the gap a state of its own — the uncertain effect — and to refuse to continue past it without evidence. This chapter explains the idea, and why cancellation cannot dissolve it.]

== Retries Assume Idempotence

Retrying after a timeout bets that repeating the request is harmless. Stripe makes the bet safe for its own API: a client sends an `Idempotency-Key`, Stripe stores the first response and returns it to retries.#src(34) Temporal recommends that activities be idempotent so retries cause no duplicate effects.#src(29) Idempotence, though, is a property of the receiver. An agent runtime calling arbitrary tools rarely knows whether a tool has it, so retrying by default makes a claim on behalf of every system the agent touches.

== The Effect Fence and the Uncertain Effect

Fabric fixes a point in each action's life, the _effect fence_: the confirmed durable transition from queued to started, which precedes any body that may affect an external system.#src(3) The fence divides every failure into two cases. Before it, nothing can have acted: a stop is a definite "not started", and recovery sends the call back through the policy. After it, the body may have acted: if its result was never committed, the action is an _uncertain effect_.#src(2)

#fig(fig-fence(), caption: [The fence divides a call's life. A loss to its left leaves nothing to explain; a loss to its right leaves an effect only the external system can account for.])

An uncertain effect blocks further dependent progress: an agent's next model turn waits, and the uncertainty never turns silently into a failure the model reads.#src(2) Fabric's oracle comparison marks this as a deliberate departure from its reference implementation, where a crash mid-tool either re-ran the tool on recovery or wedged the run.#src(8)

== Three Ways Out

Uncertainty ends by evidence, in one of three ways, or by an explicit decision to go on without it.#src(2, 9)

- *A replay contract.* The application may declare that a tool is safe to start again, a bounded number of times: a read, which changes nothing, or a write made idempotent with a key that stays the same across attempts. Neither a timeout nor a "read-only" label proves that; the declaration is the application's promise. A replayed call that needed an approval asks for it again first.
- *Reconciliation.* A person or a reconciler checks the external system by the action's key and records the actual result, encoded exactly as the tool would have returned it. The body is never called again merely to find out whether it ran.
- *Late settlement.* Some effects outlive their task, such as a workflow that compensates after cancellation. Such a tool can deliver its own result after it was stopped, as evidence for the same call; it never starts another effect.

The exception is `tool.unconfirmed_reconciliation`, for when nobody can yet say what happened. The model reads that the effect may or may not have happened, and the run goes on without the answer. The open question passes to the application: it tracks the answer from there, and its policy must refuse a second call that would repeat the effect.#src(9)

#codefile("recording what actually happened")[
```rust
// finance has checked the provider using the action's idempotency key
let assert Ok(content) =
  tool.reconciliation(refund_definition, Ok(Refund(id: "r-1")))
fabric.reconcile(handle, uncertain.reference, content)
```
]

== Cancellation Proves Less Than It Seems

Mainstream runtimes treat cancellation as a request. Go's `context` closes a `Done` channel when work should stop, and a cancel function does not wait for the work to stop;#src(35) .NET describes cooperative cancellation in which the listener decides how to respond.#src(36) On the BEAM a process can be killed outright, but killing the process that sent a request does not unsend it.

Fabric's design keeps the claims apart: cancellation stops business continuation and keeps unresolved evidence open, and a local task exit or an accepted stop request does not claim the remote effect stopped.#src(2) A cancelled agent passes through a _stopping_ phase in which its tasks are stopped and late settlements are awaited, each only up to its tool's `settle_within` bound, and it ends with any action past its fence still uncertain unless that action's late result arrived.#src(2, 8) Dropping a handle cancels nothing, because the run lives in the store.#src(1)

#fig(fig-stop-claims(), caption: [Four claims a stop can make, in increasing strength. Fabric records which one it has and closes business routing on the first. A stopping run waits for a tool's late settlement only up to its `settle_within` bound; an owned external job's cleanup stays open until terminal remote evidence arrives.])

#keyidea(title: "Novel in Fabric")[An effect that may have happened is a state of its own, neither error nor success. It blocks dependent progress, survives cancellation and restart, and ends by evidence: a declared replay, a reconciliation, or the tool's own late result. An unconfirmed reconciliation lets the run go on without it, and hands the open question to the application.]

// ═════════════════════════════════════════════════════════════
= Recovery
// ═════════════════════════════════════════════════════════════

#opening[Recovery tests every earlier chapter at once. A node has died with a model call in flight, two tool results committed, one body past its fence, and an approval answered but not yet used. The new owner must decide what to do with each. Because every action sits on one side of its fence or the other, the answer is a short list of rules.]

== Piece by Piece

#fig(fig-recovery(), caption: [Recovery, piece by piece. Committed results are reused; work before its fence meets current policy again; work after its fence stays uncertain unless the application promised it could be repeated.])

Two rows teach the most. A queued action that no answer approved passes the policy again with the recovering context, because the record is unsigned and the world may have changed.#src(5) A queued action that _was_ approved asks for the same approval again, because the context it was approved with was live and is gone: a stored answer grants a later owner no authority.#src(2) For the same reason an approved call whose body is replayed, after a crash, a timeout or a lost runner, asks for its approval again before it starts.#src(2, 9) And when some results of a batch are committed and another body was running, recovery keeps the committed results and repeats no successful tool merely because its batch was incomplete#src(2) — the property the graph-shaped agent lacked.

A durable pause survives the loss of every process and the approved call runs once; Fabric's oracle comparison records this as a match with its reference implementation, while noting that equal observable behaviour does not make the two storage guarantees identical.#src(8)

== Families of Runs

Agents delegate to sub-agents, and graphs own child runs. Each child has its own record, and ownership is a durable two-way _attachment_: a record counts as a child only if it names its parent and the parent names it back.#src(3, 2) A record planted under the expected child id by someone else is therefore refused rather than adopted. A child's approvals and uncertain effects surface through its parent, and a whole family can share one budget for work, child starts and nesting depth, so a fan-out of sub-agents cannot escape the limit its root declared.#src(2)

== What Recovery Does Not Promise

Recovery has a latency — lease expiry plus the sweeper's scan plus earlier work — and no guaranteed bound.#src(2) A record on a directory store may lose a recent fence on power loss.#src(2) And no recovery can say what happened outside: it can only refuse to guess.

#keyidea[Recovery reuses what was committed, re-decides what had not started, and refuses to guess about what had. Every piece of work falls into exactly one of those cases because of where the fence fell.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Proposals, Decisions and Evidence]
// ═════════════════════════════════════════════════════════════

#opening[An agent runtime is easy to describe as a loop and hard to build as a system. The loop settles almost nothing. Each chapter of this booklet found the same answer to a different question: the things that make an agent safe live outside the model, in code and records it cannot reach.]

Fabric sorts what an agent produces into three kinds. The model produces _proposals_: tool calls, routes, answers, decoded against typed codecs and never trusted to authorize themselves. The application produces _decisions_: a policy for every call; an approval tied to one question and re-decided when used; a handover that ends a run at a call belonging elsewhere. The world produces _evidence_: a committed result, a reconciliation, a late settlement. Execution advances only when a decision is committed and, past a fence, only when evidence has arrived or the application has explicitly taken the open question over.

Most of the mechanisms are old: compare-and-set, leases and fencing tokens, idempotency keys, complete mediation. Fabric's contribution is to apply them to a loop whose control flow a model chooses — and to add two ideas of its own: the uncertain effect as a first-class state, and the handover as a way to end a run at a call that is not the agent's to make.

The questions travel to any other framework. When the step limit is reached, what happens to the tool requested on the last step? When a tool times out, what does the model read? When an approval arrives, which question does it answer, and is the decision made again? When a process dies after a request was sent, what does the new owner believe? The answers decide whether an agent is a demonstration or a system.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–10 are Fabric's own documents at version 0.8.0; entries 11–48 are papers, specifications, documentation and a reference implementation; entry 49 is the PostgreSQL adapter's README at release `fabric_postgres-v0.7.0` (commit ef61fb5), entry 50 the same README at release `fabric_postgres-v0.8.0` (commit a278b22), for Fabric 0.9, entry 51 the same README at release `fabric_postgres-v0.9.0` (commit 49471ba), for Fabric 0.10, and entry 52 the same README at release `fabric_postgres-v0.10.0` (commit 942bcbc), for Fabric 0.11. Bracketed numbers in the text, such as #src(2), point to them.
]

#let gh = "https://github.com/gleam-dream/fabric/blob/v0.8.0/"
#let works = (
  ("Fabric README", "gleam-dream/fabric on GitHub", gh + "README.md"),
  ("Fabric design layer", "gleam-dream/fabric on GitHub", gh + "docs/design/design.typ"),
  ("Fabric design vocabulary", "gleam-dream/fabric on GitHub", gh + "docs/design/CONTEXT.typ"),
  ("Agents retain their own controller and compose as managed graph children", "Fabric ADR", gh + "docs/adr/0002-retain-agent-controller-and-managed-composition.md"),
  ("Treat the record store as a trust boundary and recheck queued work", "Fabric ADR", gh + "docs/adr/0020-treat-the-record-store-as-a-trust-boundary.md"),
  ("Hand a call over by policy decision and end the agent run", "Fabric ADR", gh + "docs/adr/0021-hand-a-call-over-by-policy-and-end-the-run.md"),
  ("Bind a proof to the request it answers", "Fabric ADR", gh + "docs/adr/0024-bind-a-proof-to-the-request-it-answers.md"),
  ("Fabric oracle ledger", "gleam-dream/fabric on GitHub", gh + "docs/ORACLE.md"),
  ("fabric/tool (module documentation)", "gleam-dream/fabric on GitHub", gh + "src/fabric/tool.gleam"),
  ("fabric/policy (module documentation)", "gleam-dream/fabric on GitHub", gh + "src/fabric/policy.gleam"),
  ("ReAct: Synergizing Reasoning and Acting in Language Models", "Yao et al., arXiv 2022", "https://arxiv.org/abs/2210.03629"),
  ("MRKL Systems: A modular, neuro-symbolic architecture that combines large language models, external knowledge sources and discrete reasoning", "Karpas et al., arXiv 2022", "https://arxiv.org/abs/2205.00445"),
  ("Toolformer: Language Models Can Teach Themselves to Use Tools", "Schick et al., arXiv 2023", "https://arxiv.org/abs/2302.04761"),
  ("Function calling and other API updates", "OpenAI, 13 June 2023", "https://openai.com/index/function-calling-and-other-api-updates/"),
  ("Introducing Structured Outputs in the API", "OpenAI, 6 August 2024", "https://openai.com/index/introducing-structured-outputs-in-the-api/"),
  ("Tool use with Claude", "Anthropic documentation", "https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview"),
  ("Parallel tool use", "Anthropic documentation", "https://platform.claude.com/docs/en/agents-and-tools/tool-use/parallel-tool-use"),
  ("Building effective agents", "Anthropic, 19 December 2024", "https://www.anthropic.com/engineering/building-effective-agents"),
  ("JSON Schema: A Media Type for Describing JSON Documents (2020-12)", "json-schema.org", "https://json-schema.org/draft/2020-12/json-schema-core"),
  ("Model Context Protocol, 2025-06-18 — Tools", "modelcontextprotocol.io", "https://modelcontextprotocol.io/specification/2025-06-18/server/tools"),
  ("Graph API overview — Recursion limit; Pregel", "LangGraph documentation", "https://docs.langchain.com/oss/python/langgraph/graph-api"),
  ("Running agents — max_turns", "OpenAI Agents SDK documentation", "https://openai.github.io/openai-agents-python/running_agents/"),
  ("Interrupts", "LangGraph documentation", "https://docs.langchain.com/oss/python/langgraph/interrupts"),
  ("Human-in-the-loop", "OpenAI Agents SDK documentation", "https://openai.github.io/openai-agents-python/human_in_the_loop/"),
  ("Checkpointers", "LangGraph documentation", "https://docs.langchain.com/oss/python/langgraph/checkpointers"),
  ("Pregel: A System for Large-Scale Graph Processing", "Malewicz et al., SIGMOD 2010", "https://doi.org/10.1145/1807167.1807184"),
  ("Statecharts: A visual formalism for complex systems", "David Harel, Science of Computer Programming 8(3), 1987", "https://doi.org/10.1016/0167-6423(87)90035-9"),
  ("Workflow Definition — deterministic constraints", "Temporal documentation", "https://docs.temporal.io/workflow-definition"),
  ("What is a Temporal Activity?", "Temporal documentation", "https://docs.temporal.io/activities"),
  ("Durable orchestrator code constraints", "Microsoft Learn", "https://learn.microsoft.com/en-us/azure/durable-task/common/durable-task-code-constraints"),
  ("Key Concepts — Durable execution", "Restate documentation", "https://docs.restate.dev/concepts/durable_execution"),
  ("Leases: An Efficient Fault-Tolerant Mechanism for Distributed File Cache Consistency", "Gray and Cheriton, SOSP 1989", "https://doi.org/10.1145/74850.74870"),
  ("How to do distributed locking", "Martin Kleppmann, 8 February 2016", "https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html"),
  ("Idempotent requests", "Stripe API reference", "https://docs.stripe.com/api/idempotent_requests"),
  ("Package context", "Go standard library", "https://pkg.go.dev/context"),
  ("Cancellation in Managed Threads", "Microsoft Learn (.NET)", "https://learn.microsoft.com/en-us/dotnet/standard/threading/cancellation-in-managed-threads"),
  ("Prompt injection attacks against GPT-3", "Simon Willison, 12 September 2022", "https://simonwillison.net/2022/Sep/12/prompt-injection/"),
  ("You can't solve AI security problems with more AI", "Simon Willison, 17 September 2022", "https://simonwillison.net/2022/Sep/17/prompt-injection-more-ai/"),
  ("Not what you've signed up for: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection", "Greshake et al., arXiv 2023", "https://arxiv.org/abs/2302.12173"),
  ("LLM01:2025 Prompt Injection", "OWASP GenAI Security Project", "https://genai.owasp.org/llmrisk/llm01-prompt-injection/"),
  ("LLM06:2025 Excessive Agency", "OWASP GenAI Security Project", "https://genai.owasp.org/llmrisk/llm062025-excessive-agency/"),
  ("The Dual LLM pattern for building AI assistants that can resist prompt injection", "Simon Willison, 25 April 2023", "https://simonwillison.net/2023/Apr/25/dual-llm-pattern/"),
  ("Defeating Prompt Injections by Design", "Debenedetti et al., arXiv 2025", "https://arxiv.org/abs/2503.18813"),
  ("The lethal trifecta for AI agents: private data, untrusted content, and external communication", "Simon Willison, 16 June 2025", "https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/"),
  ("The Confused Deputy (or why capabilities might have been invented)", "Norm Hardy, ACM SIGOPS OSR 22(4), 1988", "https://doi.org/10.1145/54289.871709"),
  ("The Protection of Information in Computer Systems", "Saltzer and Schroeder, Proceedings of the IEEE 63(9), 1975", "https://web.mit.edu/Saltzer/www/publications/protection/"),
  ("CWE-367: Time-of-check Time-of-use (TOCTOU) Race Condition", "MITRE", "https://cwe.mitre.org/data/definitions/367.html"),
  ("BeamWeaver", "caudena/beam_weaver on GitHub", "https://github.com/caudena/beam_weaver"),
  ("Fabric PostgreSQL adapter README, release fabric_postgres-v0.7.0", "gleam-dream/fabric on GitHub", "https://github.com/gleam-dream/fabric/blob/ef61fb55fd0e212ea328b80b0b74d5eaaebfde97/integrations/fabric_postgres/README.md"),
  ("Fabric PostgreSQL adapter README, release fabric_postgres-v0.8.0", "gleam-dream/fabric on GitHub", "https://github.com/gleam-dream/fabric/blob/a278b2231bd4b4c89f5cf15d1cb7c258f25179e8/integrations/fabric_postgres/README.md"),
  ("Fabric PostgreSQL adapter README, release fabric_postgres-v0.9.0", "gleam-dream/fabric on GitHub", "https://github.com/gleam-dream/fabric/blob/49471ba63ea0feec6dd51b945ce64be73849eca8/integrations/fabric_postgres/README.md"),
  ("Fabric PostgreSQL adapter README, release fabric_postgres-v0.10.0", "gleam-dream/fabric on GitHub", "https://github.com/gleam-dream/fabric/blob/942bcbcabab21b5c5937b46e0eeb84d42c81ed04/integrations/fabric_postgres/README.md"),
)

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 8.6pt)
  for (i, (title, source, url)) in works.enumerate() {
    block(above: 0.72em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 6.2pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5.4pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
