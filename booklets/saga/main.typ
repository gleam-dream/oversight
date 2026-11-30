#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Settling Effects: Sagas, Compensation and the Unknown Outcome",
  short-title: "Settling Effects")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 22mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · Saga 0.3", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Settling\ Effects]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Sagas, compensation, durable execution\ and the outcome nobody saw]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Sagas · Graphs · Undo · Uncertainty · Checkpoints", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on the concepts behind Saga", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Settling Effects]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Long-lived work, compensation, and what to do\ when you cannot know whether it happened]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam against Saga 0.3.0, typeset with Rust syntax highlighting.\
    Bracketed numbers such as #src(1) point to the numbered works at the end.])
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
= The Long-Lived Transaction
// ═════════════════════════════════════════════════════════════

#opening[A database transaction promises that all of its changes happen or none do, and that nobody sees it half-finished. The promise is paid for in locks, and the price grows with time. Most business operations are not quick: an order reserves stock, charges a card, books a courier and may wait for a person. This chapter starts where the saga started, with a 1987 paper about transactions that last too long, and draws out the distinction everything else depends on: a compensation is not a rollback.]

== Why Long Transactions Hurt

Hector Garcia-Molina and Kenneth Salem defined a *long-lived transaction* (LLT) as one whose execution, even without interference, takes a substantial amount of time, possibly hours or days.#src(1) To run a transaction atomically, a database usually locks what it touches until it commits. An LLT touches many objects for a long time, so it blocks more of the short transactions around it and is more likely to deadlock or abort itself.#src(1)

Their running example is an airline. A traveller's transaction reserves seats on several flights and pauses for customer input after each one. Held as one transaction, it keeps every seat locked until the last is booked, although nothing in the business requires that: once the first seat is taken, other travellers could book that flight too. What the business does require is that the trip is booked completely or, if it cannot be, that the seats already taken are given back.#src(1)

#fig(fig-llt(), caption: [The cost of atomicity over hours. A long-lived transaction keeps every lock until it commits, so ordinary transactions queue behind it (A). Split into short transactions that each commit, the same work holds a lock only while one piece runs (B).])

== The Saga and Its Guarantee

They called such an operation a *saga*: a sequence of transactions $T_1 … T_n$, each committed on its own, where every $T_i$ except the last has a *compensating transaction* $C_i$. The system guarantees one of two executions: all of $T_1 … T_n$, or a prefix $T_1 … T_j$ followed by $C_j … C_1$.#src(1) Other transactions may see a partial saga, and nobody is told when its effects are later compensated.#src(1) Atomicity is traded for a business-level promise: the operation does not end half-done.

#fig(fig-guarantee(), caption: [The saga guarantee. Either every step commits, or a prefix commits and its compensations run in reverse order.])

== Compensation Is Not Rollback

The key idea is in the definition of $C_i$. A compensating transaction undoes the actions of $T_i$ "from a semantic point of view", but it does not necessarily return the database to the state before $T_i$ began.#src(1) Cancelling a seat adds one back to the free count; it cannot write back the old count, because others have booked and cancelled since.#src(1)

A rollback restores bytes. A compensation is a new, forward action whose business meaning cancels an earlier one. That has three consequences that shape every saga system since: a compensation is application code, because only the application knows that a refund cancels a charge; a compensation can fail, and the 1987 paper's answer for a compensation that cannot complete is manual intervention, with the saga left pending until it is repaired;#src(1) and some actions (an email sent, a parcel shipped) have no compensation at all.

#keyidea[A rollback restores the earlier state. A compensation is a new action that cancels the business meaning of an earlier one, against whatever the world has become since. It can fail, and some actions have none.]

When a failure interrupts a saga, the paper describes *backward recovery*, which compensates what ran, and *forward recovery*, which completes the missing steps from a save-point. It also extends the model to *parallel sagas* that fork concurrent work, compensated in the reverse of the order in which the work was done.#src(1) That is a dependency graph in all but name.

The 1987 model rests on two assumptions modern sagas do not have. Each step was a database transaction, which either commits or aborts, and the saga's progress was recorded in the same database log.#src(1) Today the steps are calls to payment providers and other services over a network. Those calls are not transactions, and no shared log says whether they happened. Most of this booklet is about what changes when that certainty is gone.

// ═════════════════════════════════════════════════════════════
= Why Not One Distributed Transaction
// ═════════════════════════════════════════════════════════════

#opening[If one transaction cannot hold its locks for hours, perhaps several databases can agree to commit together. Distributed commit protocols do exactly that. This chapter explains why systems that span services avoid them anyway, what the saga offers instead, and what it costs.]

== Two-Phase Commit and Its Blocking Window

In *two-phase commit* (2PC), a coordinator asks every participant to prepare; each makes its changes durable, votes yes, and waits for the decision. Gray and Lamport state the weakness plainly: the protocol blocks if the coordinator fails. If it fails right after every participant has voted, the participants cannot know whether it committed or aborted, and must wait for it, holding their locks.#src(2) Non-blocking variants exist; their Paxos Commit runs consensus over each vote and progresses while a majority of coordinators work.#src(2)

#fig(fig-2pc(), caption: [The blocking window of two-phase commit. Both participants voted yes, then the coordinator failed. Neither may decide alone, so both keep their locks until it returns.])

The practical objection is stronger. Pat Helland, after years advocating globally serialisable platforms, wrote that large applications are not built on distributed transactions, because projects that try "founder because the performance costs and fragility make them impractical".#src(3) In a microservice architecture each service owns its database, and ACID guarantees do not reach across independently managed stores.#src(4)

== Sagas of Local Transactions

The saga is what remains: each step is a local transaction in one service, and if a later step fails, compensating transactions undo the business effect of the earlier ones.#src(4, 5) Microsoft's architecture guidance gives a useful vocabulary for ordering steps. *Compensable* steps can be undone. A *pivot* is the point of no return. The *retryable* steps after it must be completed, so they must be idempotent.#src(4) Put everything that can be compensated before the pivot.

#fig(fig-pivot(), caption: [Ordering a saga around its pivot. Before it, failures are compensated; after it, they are retried to completion.])

The price is isolation. Other work sees a saga's intermediate states, which brings lost updates, dirty reads and non-repeatable reads; applications counter them by hand with semantic locks, commutative updates and careful step ordering.#src(4, 5) The same guidance warns that compensating transactions might not always succeed.#src(4) No saga coordinator, Saga included, removes this cost: isolation between concurrent business operations remains the application's design problem.

// ═════════════════════════════════════════════════════════════
= Orchestrating a Graph of Steps
// ═════════════════════════════════════════════════════════════

#opening[Someone must decide which step runs next and which compensations run after a failure. Either each service reacts to the others' events, or one program holds the workflow. This chapter places Saga in that choice, then explains its first distinctive idea: a dependency graph whose edges are typed values.]

== Choreography and Orchestration

Under *choreography*, each local transaction publishes events that trigger the next ones, with no central controller. Under *orchestration*, a coordinator tells each participant what to do, stores the state of each step and drives compensation.#src(4, 5) Choreography needs no extra component, but the flow exists only as a web of subscriptions, hard to follow and prone to cyclic dependencies; orchestration keeps the flow in one place at the cost of a coordinator that must itself be reliable.#src(4)

#fig(fig-choreo(), caption: [Two ways to coordinate the same order. Under choreography the workflow is implicit in who subscribes to what; under orchestration it is one program that issues commands and receives results.])

Saga is an orchestrator that runs inside the application. A workflow is an ordinary value; each run gets its own coordinator process on the BEAM, which starts the steps and collects their results.#src(21) The steps call whatever they call, and nothing sits between them and the coordinator. The same shape appears elsewhere: Reactor, from the Elixir Ash project, is "a dynamic, concurrent, dependency resolving saga orchestrator";#src(17) Sage, an earlier Elixir library, runs steps and compensations in process but states that it does not yet tolerate failures of the executing processes.#src(18) AWS Step Functions runs state machines as a managed service that persists execution state between transitions.#src(11)

== From Sequence to Graph

Garcia-Molina and Salem's parallel sagas already ran steps concurrently.#src(1) Modern orchestrators generalise the sequence to a directed acyclic graph: Reactor turns each step's arguments into a DAG and runs as many steps at once as dependencies allow.#src(17) A coordinator keeps, for every step, a count of dependencies not yet satisfied; when a step completes, it lowers its dependents' counts and starts any that reach zero, up to a concurrency limit.#src(22) Undo then follows the actual order of completion, newest first.

In most graph libraries a step names its inputs, "the result of step `load`", and the name is looked up at run time in a map of results. Saga threads *ports* instead. A port is an opaque, typed reference to a value produced in the graph being built; performing a step on a port returns a port for its output, and combinators pair or collect ports. The compiler checks every connection.#src(29)

```rust
saga.define("order", fn(order) {
  let loaded = saga.perform(order, load)
  let hold = saga.perform(loaded, reserve)
  let receipt = saga.perform(loaded, charge)
  saga.both(hold, receipt)
})
```

#fig(fig-diamond(), caption: [The workflow above as a graph. Every edge is a typed port. `loaded` is consumed twice but produced by one step, so `load_order` runs once per run; the two consumers are independent and may run at the same time.])

Three things follow from building the graph out of values. A cycle cannot be written, because a step can only consume a port that already exists; where other planners reject cycles and unknown references at run time, here no expression that compiles produces a cycle, and a port captured from another workflow, which still type-checks, is rejected when the definition is built.#src(26, 29) Sharing is explicit: two consumers of one port share one step, so a shared producer runs once.#src(26) And the workflow's input, output, business error and undo error are all the application's own types; the library requires no error type of its own.#src(29) The definition is built and validated once, then every run executes it with values of its own.#src(22)

// ═════════════════════════════════════════════════════════════
= Compensation, Undo and Retry
// ═════════════════════════════════════════════════════════════

#opening[The 1987 paper has one word, compensation, for everything that happens after a failure. Running systems need two. A step whose attempt just failed needs a decision: try again, substitute a value, give up. A step that succeeded earlier needs reversing if something later fails. Saga keeps these apart, because they grant different permissions.]

== A Decision for a Failed Attempt, an Undo for a Completed Step

In Saga, *compensation* is the decision taken about a failed attempt of a step. A decider sees the input, why the attempt failed and how many attempts remain, and chooses: retry (optionally after a delay), continue with a replacement output, abort and roll back, or *hold*, ending the run unresolved without undoing anything.#src(29, 22) *Undo* is the action that reverses a step known to have completed, given its input and its output.#src(29) Reactor draws the same line between a step's `compensate` callback, called when its run fails, and its `undo` callback, called when a later step fails.#src(16)

Retrying is the most common recovery and the most dangerous. Temporal retries a failed activity by default with no limit, doubling the interval from one second, and recommends idempotent activities "so retries can be processed without duplicate side effects".#src(10, 9) Step Functions attaches retriers to states, three retries by default, with `Catch` fallbacks once they run out.#src(12) Saga makes every retry an explicit decision with a finite attempt budget, so while attempts keep a finite timeout, as they do by default, every run has a bounded worst case. An attempt timeout lifted to `Infinity` with no run deadline leaves a run unbounded.#src(22)

#antipattern(
  [Retrying every failure of a step that charges money or sends a message, because "it usually works the second time".],
  [A failed attempt is not proof that nothing happened. If the charge went through and only the response was lost, the retry charges again, unless the provider deduplicates on a key both attempts share.],
  [Retry only when the provider's contract makes replay safe, and send it the step's idempotency key, which is the same for every attempt. Otherwise hold or abort, and let reconciliation decide.],
)

== Settle, Then Undo Newest First

In a graph, a failure can arrive while sibling steps are still running. Saga first *settles*: it stops starting new work and gives running siblings a short window, five seconds by default, to finish. A sibling that finishes becomes a known completion and joins the rollback; one still running when the window closes is stopped and recorded as an effect of unknown status, never undone. Then it undoes the known completions in reverse of the order in which they completed, attempts every undo even after one fails, and keeps every failure.#src(22) Cancellation, whether requested or caused by the owner going away, takes the same path.#src(22)

Both choices differ from Reactor 1.0.6, which Saga runs as a reference implementation in a set of compared scenarios. Reactor undoes in the order the steps ran, and it returns as soon as a failure is handled, so a slow sibling that completes afterwards is never undone.#src(26)

#fig(fig-siblings(), caption: [Returning at the first failure leaves a late completion in place and unreported (top). Settling first lets every known completion enter rollback, newest first (bottom).])

#keyidea[Compensation decides about a failed attempt; undo reverses a known completion. Before any undo the run waits for its siblings, so a late success is undone rather than orphaned.]

// ═════════════════════════════════════════════════════════════
= Did It Happen? The Unknown Outcome
// ═════════════════════════════════════════════════════════════

#opening[Everything so far assumed a step's result is known: it succeeded, or it failed with an error. A remote call often ends with neither. The request went out and no answer came back, or the process running it crashed, or its time ran out. The effect may or may not have happened. This is where Saga departs most from the classic saga.]

== Three Worlds, One Observation

HTTP names the safe case. A method is idempotent if many identical requests have the same intended effect as one, and such a request "can be repeated automatically if a communication failure occurs before the client is able to read the server's response"; for other methods a client should not retry unless it can detect that the original was never applied.#src(13) The IETF draft for an `Idempotency-Key` header opens with exactly this: a client whose POST timed out does not know whether the resource was created, and so does not know whether it can retry.#src(14)

#fig(fig-uncertain(), caption: [The observation that cannot be decided locally. The charge was applied and the reply lost; or the request never arrived; or it is still in flight. The caller sees a timeout in all three. Only the provider, asked under the request's key, can tell them apart.])

Durable workflow engines answer by making steps repeatable. Temporal retries activities and recommends that they be idempotent.#src(9) Azure Durable Functions warns that an external change can succeed while recording the activity's completion fails, "causing the operation to execute again", and advises stable, operation-specific idempotency keys deduplicated by the service.#src(6) Helland describes the same discipline at system scale: messaging is at least once, so a receiver must make retried messages harmless by remembering what it has already processed.#src(3)

== Idempotency Keys

The provider's side of the contract is visible in Stripe's API. The client sends an `Idempotency-Key`; Stripe saves the first response for that key and returns it to retries, refuses a reused key with different parameters, and may prune keys after 24 hours.#src(15) The IETF draft standardises the header, with distinct errors for a retry that overlaps the original and for a reused key with a different payload.#src(14)

Saga hands every step action an opaque *effect key*. Its idempotency key is the same for every attempt of one step and different for that step's undo.#src(29) Where it comes from matters. In an in-memory run it is drawn at random when the run starts: unique, but not stable, so submitting the same order again mints new keys. In a durable execution it derives from the caller's execution id, so it survives restarts and names the business operation.#src(29, 21)

#keyidea[Sending an idempotency key is a request, not a proof. The proof that a provider deduplicated is the provider's own record, read back under that key.]

== One Rule for Unknown Outcomes

Saga treats a step's outcome as *unknown* when its attempt crashes, outlives its timeout, or returns an error the step has declared to mean "maybe", such as a socket timeout after the request was sent; and when the step's own decider crashes or times out.#src(24) That declaration is how a user marks the uncertainty:

```rust
saga.effect("charge_payment", fn(reservation, key) {
  charge(reservation, idempotency_key: saga.idempotency_key(key))
})
|> saga.unknown_when(fn(error) { error == MaybeCharged })
```

An explicit decision from the step's decider applies, except a retry that cannot run. A retry decided after another step has begun settling the run is refused and recorded as superseded, whatever attempts remain. A retry with no attempt left in the step's budget fails the run with the retry limit reached after a known failure, and leaves an unknown outcome unsettled. When no decision settles an unknown outcome, the step's policy does, and the default is *reconcile*: the run ends unresolved, nothing is undone, and the completed steps are held. Rolling back is something a step opts into.#src(24, 29)

#fig(fig-unknown-rule(), caption: [The rule for unknown outcomes. Only an outcome that no decision settles reaches the step's policy. A retry refused once settling has begun is superseded; one the budget no longer allows fails a known attempt and leaves an unknown one to the policy, whose default leaves completed work in place for reconciliation.])

The reason is concrete. When crashes and timeouts rolled back by default, a provider that answered after the step's timeout "left a possibly taken charge with its reservation released".#src(24) Rolling back an uncertain payment releases stock the customer may already have paid for. Holding keeps the reservation until someone establishes what the provider did.

#block(breakable: false, pullquote[Rolling back an uncertain charge releases the stock while the money may already be taken. Saga's default is to hold both and ask.])

== Uncertainty Survives Success

A retry after an unknown attempt can succeed. That proves the retry worked, not that the earlier attempt did nothing, so Saga never lets a later decision erase an earlier unknown action.#src(22) A run that reaches its output after such an attempt ends `CompletedWithUnknownEffects`, kept as a separate variant "so a `case` matching only `Completed` cannot silently drop the uncertainty".#src(30) Every stopped run also carries a settlement: which steps were undone, which undos failed, which completions were held or had no undo, and every action whose effect is unknown.#src(30)

#fig(fig-outcome(), caption: [The five ways a run ends and what each carries. Only a clean `Completed` is the plain output; the outcome classifier reports a stopped run as definite only when every effect is known and nothing is left in place.])

#antipattern(
  [Treating every result other than `Completed` as a plain failure to retry.],
  [A completion with unknown effects and an unresolved run both describe effects that may have happened. Retrying the business operation on either can repeat a payment or a shipment.],
  [Keep the whole outcome for audit. Route anything unknown to reconciliation, not to retry.],
)

// ═════════════════════════════════════════════════════════════
= Durable Execution and Interrupted Effects
// ═════════════════════════════════════════════════════════════

#opening[An in-memory run dies with its process. Durable execution keeps progress in storage so that another process, perhaps on another machine, can carry the work on. The field has converged on replaying an event history. Saga uses a snapshot instead, and the difference comes down to one question: what to do with an action that was started and never reported back.]

== Replaying a History, or Restoring a Snapshot

Temporal records every workflow as an event history. After a failure, the workflow code runs again from the start, and the commands it emits are compared with the history; that is why workflow code must be deterministic, and why API calls and database queries belong in activities.#src(7, 8) Azure Durable Functions does the same: orchestrators are event-sourced, re-execute to rebuild local state, replay recorded activity results, and must be deterministic.#src(6) Step Functions Standard workflows run each task exactly once unless a retry is configured.#src(11)

#fig(fig-replay-vs-records(), caption: [Two ways to make progress durable. A history engine appends events and re-executes workflow code against them. Saga saves a snapshot of the run's state and restores it; completed steps are never run again, and the workflow code carries no determinism rule.])

Saga saves a snapshot: the input, the completed steps and their outputs, the undo journal and the actions in flight. It never saves code. Behaviour comes from the deployed definition, so the obligation moves: instead of deterministic code, Saga needs the restoring definition to be the one that saved. It fingerprints the workflow's version, shape and step versions, and refuses to restore under a changed fingerprint.#src(23) The design weighed an append-only log and kept the snapshot, because a log would mean replaying events and maintaining a second model of the run.#src(25)

== Commit Before Permission

The central rule is an ordering: an action's admission and its input are saved before the step is allowed to touch the outside world.#src(23) If the coordinator is lost before that save, no permission was ever granted and the action is simply prepared again. If it is lost after the result is saved, the result is reused. Only the window between permission and saved result holds doubt.

#fig(fig-commit-permission(), caption: [Commit before effect permission. A loss before the input is saved costs nothing; a saved result is reused. Only an action lost between permission and its saved result is uncertain.])

== Evidence, Not Replay

This is where Saga parts company with the history engines. They answer the interrupted action by running it again and relying on idempotency. Saga asks the application. Each durable step carries a *resolver*, which receives the interrupted action's input and its original key and returns evidence: `Completed` with the result, `Failed` with an error, `NotSent` when absence is proven, or `MaybeSent`. Only `NotSent` permits running the action again, under the same key; `MaybeSent` suspends the execution until someone can establish what happened.#src(31, 23) The design puts it without qualification: interrupted effects are resolved "by evidence, never by replay".#src(23)

```rust
saga.effect("post", post)
|> durable.recoverable(version: "1", input: text, output: text,
  resolve: fn(operation, _key) {
    case recorded_posting(operation) {
      Ok(Some(receipt)) -> durable.Completed(receipt)
      Ok(None) -> durable.NotSent
      Error(_) -> durable.MaybeSent
    }
  })
```

The canonical case is a local database write. A posting commits in the application's own transaction, and the runner is lost before Saga records it. Sharing a database does not make the two writes atomic, and a missing checkpoint is never evidence that the posting rolled back; the resolver reads the posting record and restores the result, so the posting is not repeated.#src(28) It answers `NotSent` only when the read proves the posting never committed; a read that fails proves nothing, so it answers `MaybeSent`. Garcia-Molina and Salem left a stuck saga pending for manual repair;#src(1) Saga reaches the same place with a typed, listable suspension.

#antipattern(
  [Letting a job queue redeliver a durable workflow and treating the redelivery as permission to resubmit the payment.],
  [Redelivery means the previous driver stopped, not that the payment failed. Resubmitting can charge twice.],
  [Drive the same execution id again. The saga resumes from its snapshot and asks the resolver about the interrupted action; a redelivery never authorises repeating an effect.#src(28)],
)

== Leases and Fencing

Several workers may try to drive one execution, so storage hands out a *claim*. The idea is old: Gray and Cheriton defined a lease in 1989 as "a contract that gives its holder specified rights over property for a limited period of time".#src(20) A lease alone is not enough. A holder paused longer than its lease can wake and write after another took over; the fix is a *fencing token*, a number that grows with every acquisition, which storage uses to reject writes carrying an older one.#src(19) Saga's claims carry such a generation, and every checkpoint write names the claim it holds, so a stale owner is refused.#src(23)

#fig(fig-fencing(), caption: [Fencing with claim generations. Runner A's lease expires while it is paused; runner B claims generation 2 and commits; A's late commit is refused. The call A made before pausing is not undone by any of this.])

Fencing protects saved progress; it cannot recall a call already made.#src(23) That is why fencing and resolvers are both needed. Saga also separates stopping from cancelling: a driver that times out or dies leaves the execution resumable, and only an explicit cancel records the intent to roll back.#src(31, 23)

== Deploying and Operating Sagas

A typical deployment puts Saga behind a durable job queue. The API writes the order and enqueues a job in one database transaction; a worker drives the saga under a stable execution id derived from the order; checkpoints and claims live in a database; steps call inventory, payments and shipping with keys derived from that id.#src(27, 21) Saga itself schedules nothing: it lists executions by state, and the application decides when to drive them.#src(21) In the gleam-dream checkout application, Grind delivers the durable runs, a job's cancellation becomes durable saga cancellation, and a sweeper resolves stale orders from the saved outcome without running a step.#src(27)

#fig(fig-deploy(), caption: [A typical deployment. The order and its job commit together; a worker drives the saga by a stable id; steps call services with keys derived from it; suspended executions go to reconciliation and are driven again once the evidence is in.])

What goes wrong in production is predictable. Retries without keys duplicate charges. Suspended executions pile up unless someone owns reconciliation. A driver retried before the previous owner's lease expires finds the execution busy, so retry windows must outlast the storage's owner-loss window. A deployment that changes a step's meaning must change its version, and executions saved under the old version can no longer be restored by the new one, so they must be finished first.#src(23) And compensations fail: the settlement records each failed undo, but someone still has to act on it.

#keyidea[Durability in Saga is three rules. Save before you act. Restore, never re-run, what was saved. For what was started and never saved, ask for evidence, and suspend rather than guess.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Settling, Not Hoping]
// ═════════════════════════════════════════════════════════════

#opening[The saga began as an answer to locks: a long transaction became a sequence of short ones, and atomicity became a business promise to finish the work or compensate what was done. Forty years later the steps are calls to services that no transaction coordinator reaches, and the hardest failure is not an error but silence.]

Saga's answer has two ideas worth carrying to any ecosystem. The first is to build the workflow as a graph of typed values, so that the compiler checks every connection's type and rules out cycles, building the definition rejects a port captured from another workflow, and a shared step runs once. The second is to treat an unobserved effect as a first-class outcome: record it, never let a later success erase it, hold rather than roll back when nobody decided, and on recovery ask for evidence instead of re-running the call.

None of this makes a remote effect transactional, and Saga does not claim to. An idempotency key is a request, isolation between sagas is the application's design, and some effects cannot be reversed. What a saga coordinator can give is an honest account of which steps completed, which were undone, which are held and which nobody can yet vouch for. The application, with its own records and its providers', does the rest.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–20 are papers, specifications and documentation about the field. Entries 21–31 are Saga's README, design documents, decision records and source, and the ecosystem design that composes it.
]

#let works = (
  ("Sagas", "Hector Garcia-Molina and Kenneth Salem, SIGMOD 1987", "https://www.cs.cornell.edu/andru/cs711/2002fa/reading/sagas.pdf"),
  ("Consensus on Transaction Commit", "Jim Gray and Leslie Lamport, ACM TODS 31(1), 2006", "https://lamport.azurewebsites.net/video/consensus-on-transaction-commit.pdf"),
  ("Life beyond Distributed Transactions: an Apostate's Opinion", "Pat Helland, CIDR 2007", "https://www.cidrdb.org/cidr2007/papers/cidr07p15.pdf"),
  ("Saga design pattern", "Azure Architecture Center, Microsoft Learn", "https://learn.microsoft.com/en-us/azure/architecture/patterns/saga"),
  ("Pattern: Saga", "Chris Richardson, microservices.io", "https://microservices.io/patterns/data/saga.html"),
  ("Durable orchestrations overview", "Azure Durable Functions, Microsoft Learn", "https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-orchestrations"),
  ("Temporal Workflow Execution overview", "Temporal documentation", "https://docs.temporal.io/workflow-execution"),
  ("Temporal Workflow Definition — deterministic constraints", "Temporal documentation", "https://docs.temporal.io/workflow-definition"),
  ("What is a Temporal Activity?", "Temporal documentation", "https://docs.temporal.io/activities"),
  ("What is a Temporal Retry Policy?", "Temporal documentation", "https://docs.temporal.io/encyclopedia/retry-policies"),
  ("Choosing workflow type in Step Functions", "AWS Step Functions Developer Guide", "https://docs.aws.amazon.com/step-functions/latest/dg/choosing-workflow-type.html"),
  ("Handling errors in Step Functions workflows", "AWS Step Functions Developer Guide", "https://docs.aws.amazon.com/step-functions/latest/dg/concepts-error-handling.html"),
  ("RFC 9110: HTTP Semantics, §9.2.2 Idempotent Methods", "IETF, June 2022", "https://www.rfc-editor.org/rfc/rfc9110.html#name-idempotent-methods"),
  ("The Idempotency-Key HTTP Header Field (draft-09, Internet-Draft)", "IETF HTTPAPI Working Group", "https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/"),
  ("Idempotent requests", "Stripe API Reference", "https://docs.stripe.com/api/idempotent_requests"),
  ("Reactor.Step (v1.0.6)", "Ash project, HexDocs", "https://reactor.hexdocs.pm/1.0.6/Reactor.Step.html"),
  ("Reactor README (v1.0.8)", "Ash project, HexDocs", "https://reactor.hexdocs.pm/readme.html"),
  ("Sage README (v0.6.3)", "HexDocs", "https://sage.hexdocs.pm/readme.html"),
  ("How to do distributed locking", "Martin Kleppmann, 2016", "https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html"),
  ("Leases: An Efficient Fault-Tolerant Mechanism for Distributed File Cache Consistency", "Cary G. Gray and David R. Cheriton, SOSP 1989", "https://courses.cs.duke.edu/spring15/cps210/readings/leases-sosp89.pdf"),
  ("Saga README", "gleam-dream/saga", "https://github.com/gleam-dream/saga/blob/main/README.md"),
  ("Execution design", "gleam-dream/saga design layer", "https://github.com/gleam-dream/saga/blob/main/docs/design/execution/design.typ"),
  ("Durability design", "gleam-dream/saga design layer", "https://github.com/gleam-dream/saga/blob/main/docs/design/durability/design.typ"),
  ("One rule for unknown outcomes (decision record)", "gleam-dream/saga", "https://github.com/gleam-dream/saga/blob/main/docs/adr/0016-one-rule-for-unknown-outcomes.md"),
  ("Checkpoints are saved as records (decision record)", "gleam-dream/saga", "https://github.com/gleam-dream/saga/blob/main/docs/adr/0017-checkpoints-are-saved-as-records.md"),
  ("Oracle: Reactor 1.0.6", "gleam-dream/saga, docs/ORACLE.md", "https://github.com/gleam-dream/saga/blob/main/docs/ORACLE.md"),
  ("Applications design — checkout", "gleam-dream/oversight design layer", "https://github.com/gleam-dream/oversight/blob/main/docs/design/applications/design.typ"),
  ("A committed local database effect is reconciled by an application resolver (decision record)", "gleam-dream/saga", "https://github.com/gleam-dream/saga/blob/main/docs/adr/0012-committed-local-effects-are-reconciled-by-resolvers.md"),
  ("Workflow definitions (source)", "gleam-dream/saga, src/saga.gleam", "https://github.com/gleam-dream/saga/blob/main/src/saga.gleam"),
  ("saga/execution module (source)", "gleam-dream/saga, src/saga/execution.gleam", "https://github.com/gleam-dream/saga/blob/main/src/saga/execution.gleam"),
  ("saga/durable module (source)", "gleam-dream/saga, src/saga/durable.gleam", "https://github.com/gleam-dream/saga/blob/main/src/saga/durable.gleam"),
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
