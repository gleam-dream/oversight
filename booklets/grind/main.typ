#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Durable Work: Background Jobs, PostgreSQL and the Uncertain Effect",
  short-title: "Durable Work")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 18mm, cover-art())
  #place(top + left, dx: 16mm, dy: 12mm,
    label-text("Gleam · PostgreSQL · Erlang/OTP", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 146mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Durable\ Work]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Background jobs, PostgreSQL queues\ and the effect nobody can see]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Admission · Leases · Fences · Retries · Uncertainty · Retention", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on durable background work", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Durable Work]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      The concepts behind Grind, and behind\ every job queue that lives in a database]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, block(width: 92mm, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam against the public API of Grind 0.3, typeset without syntax highlighting. Statements about Grind are checked against its source and design documents; statements about other systems carry numbered sources.]))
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
= Why Background Jobs Exist
// ═════════════════════════════════════════════════════════════

#opening[A web request is a poor place to do slow or fallible work. It has a caller waiting, a deadline it did not choose, and a process that a deploy may kill at any moment. A background job takes the part of the work that need not finish before the reply, writes it down somewhere durable, and lets a worker carry it out later, perhaps more than once. This chapter sets out what that buys, and the vocabulary the rest of the booklet uses.]

== Work that must outlive its request

Consider an order that, once confirmed, must charge a card, send a receipt and notify a warehouse. Done inline, the request's latency is the sum of three providers', and a crash halfway leaves no record of what remains: the card may be charged with no receipt sent, and nothing in the system knows it. A background job separates *admission* from *execution*. The request records that the work must happen, which is a fast local write, and replies. A worker, perhaps on another node and minutes later, claims the record and performs the work. If it dies, the record is still there.

#fig(fig-inline-vs-job(), caption: [Two ways to confirm an order. Inline, the request carries every dependency's latency and failure; admitted, the request writes one durable row, and a worker performs the effects later with the row as the record of what remains.])

Every job system has the same parts. A *job* is a stored description of work: an input, a queue, a time it becomes eligible, and counters for attempts. A *worker definition* knows how to perform one kind of job and when to retry it. A *claim* gives one worker exclusive responsibility for one job for a while; an *acknowledgement* reports the outcome and ends that responsibility. *Recovery* decides what happens to a job whose worker vanished, and *retention* decides how long finished jobs are kept.

The systems this booklet compares differ mainly in where they store jobs and how they answer the recovery question. Sidekiq keeps jobs in Redis and Faktory in a dedicated work server.#src(29, 31) Oban (Elixir), Que and GoodJob (Ruby) and River (Go) keep them in PostgreSQL, beside the application's own tables.#src(17, 24, 25, 26) Grind belongs to the second family: a durable background-job runtime for Gleam on Erlang/OTP and PostgreSQL, which keeps typed job outcomes in PostgreSQL and runs handlers under OTP supervision.#src(32)

== Typical deployments

Job queues carry the work that surrounds a business transaction: sending mail and notifications, calling payment and shipping providers, delivering webhooks, generating documents, and, increasingly, running long agent tasks against language models. A typical deployment puts the job table in the application's primary database, runs consumers inside the same application nodes that serve requests, and gives each queue a concurrency limit per node. Operators watch queue depth, the age of the oldest due job, the age of the oldest open transaction, and the jobs that ended badly; in Grind, the uncertain listing is the queue of decisions owed. Lifecycle events help, but Grind's design is explicit that they are best-effort: the durable rows are the source of truth.#src(33)

#fig(fig-lifecycle(), caption: [The states of a Grind job. Waiting states lead to `executing` by a claim; a fenced acknowledgement ends in one of six terminal states. An attempt that ends without an acknowledgement, or a handler that says it cannot tell what happened, leads to `uncertain`, which only an attributed decision leaves.])

Grind's design states its foundation in two sentences: it admits typed work durably and fences each execution attempt, and applications own the meaning and safety of external effects.#src(33) The second half is the unusual one. Most job systems treat a job whose worker disappeared as a job to run again. Grind treats it as a job whose effect is unknown, holds it in a state called `uncertain`, and hands the decision to the application. That idea, and the machinery that makes it practical, is the booklet's main subject. Grind's scope is otherwise deliberately narrow: its README says it does not currently provide cron schedules, dependency workflows, batch coordination or cluster-wide rate limits.#src(32)

#keyidea[A job is a durable promise that some work will be attempted. Everything difficult about job systems comes from the gap between attempting work and knowing that it happened.]

// ═════════════════════════════════════════════════════════════
= PostgreSQL as a Queue
// ═════════════════════════════════════════════════════════════

#opening[Using the application's database as a job queue was long considered a mistake: databases were for state, brokers for messages. Two developments changed the argument. PostgreSQL gained a row-locking mode designed for queues, and the libraries built on it showed that the transactional guarantees a database already has are what a job system needs most.]

== Claiming without waiting

A queue table has many consumers, and each wants the oldest eligible job nobody else is working on. Selecting a candidate and then updating it races: two consumers can pick the same row. `SELECT … FOR UPDATE` closes the race but serialises the consumers, because the second blocks on the first one's lock until its transaction ends.

Early PostgreSQL queues worked around this with *advisory locks*, application-defined locks held in memory that the database does not tie to rows.#src(5) Que's README describes the benefit as workers not blocking each other "as often occurs with SELECT FOR UPDATE-style locking".#src(24) GoodJob uses session-level advisory locks the same way.#src(25) The cost is that the lock lives outside the row it protects, and the application must keep the two consistent.

PostgreSQL 9.5, released in January 2016, added `SKIP LOCKED` to the row-locking clause.#src(2) Rows that cannot be locked immediately are skipped instead of waited for. The documentation is candid about the trade: skipping gives an inconsistent view of the data, unsuitable for general work, "but can be used to avoid lock contention with multiple consumers accessing a queue-like table".#src(1) A claim becomes one statement: select the first due rows in order, lock those that are free, mark them executing.

#fig(fig-skip-locked(), caption: [Three consumers claiming from one table. Each claim locks up to its free capacity in order and passes over rows another consumer holds, so no claim waits for another's transaction and concurrent claims take disjoint rows.])

Oban's basic engine claims with `FOR UPDATE SKIP LOCKED`, ordered by priority, scheduled time and identifier.#src(16) Grind orders by available time and identifier and uses `FOR NO KEY UPDATE`, the weaker exclusive lock, which still blocks other writers but lets a lock that only protects the row's key coexist with it.#src(33, 5) Either way the order is a selection order, not a fairness guarantee, and a consumer's capacity is a per-node limit: nodes do not coordinate.#src(33)

== The cost of a busy table

PostgreSQL never updates a row in place. An `UPDATE` writes a new version and leaves the old one, which must survive while any transaction might still see it; `VACUUM` reclaims it later.#src(4) A job row is rewritten at every step of its life, so a queue table produces dead versions at the rate it processes work.

#fig(fig-mvcc(), caption: [The versions behind one job. Each step writes a new version and leaves a dead one. While a snapshot that predates them is open, `VACUUM` cannot remove them, and every claim's scan pays for stepping over them.])

Brandur Leach documented the failure mode in 2015 for a Que installation. A long-running transaction elsewhere in the database held back the horizon below which dead versions could be removed; dead tuples approached 100,000, and the median time to lock a job rose about fifteenfold within an hour, until the queue grew faster than workers could drain it.#src(6) The lesson generalises to every PostgreSQL queue: keep transactions short on the job database, and alert on the age of the oldest open transaction.

#antipattern(
  [Running long reports against the database that holds a busy job table, or holding a transaction open across an external call inside a handler.],
  [Dead job versions cannot be vacuumed while the old snapshot is open. Claims slow, the queue grows, and a growing queue produces still more dead versions.#src(6)],
  [Keep transactions on the job database short; send long reads to a replica; bound statements with timeouts; watch the oldest open transaction.],
)

== Waking the workers

A consumer must learn that a job has arrived. The simplest answer is to poll the claim statement on a timer; Grind polls each queue every 250 milliseconds by default, and polling is its only wake-up mechanism.#src(33) PostgreSQL also offers a push channel. `NOTIFY` is transactional: notifications sent inside a transaction are delivered only when it commits, and the documentation describes no storage for a session that was not listening.#src(3) Oban's default notifier is built on it, with the caveat that it does not work behind PgBouncer in transaction mode.#src(17, 23) Because a disconnected listener misses notifications, a notification is only a hint to look; systems that use one still poll as a backstop.

#keyidea[A PostgreSQL queue is a table that is rewritten constantly. `SKIP LOCKED` makes the claim cheap; short transactions keep it cheap.]

// ═════════════════════════════════════════════════════════════
= Admission and Delivery Guarantees
// ═════════════════════════════════════════════════════════════

#opening[A job is only useful if it exists exactly when the business change that called for it exists, and every job system advertises some delivery guarantee. Both are questions about the boundaries between stores: between the application's database and the queue, and between the queue and the outside world. This chapter covers the dual-write problem, the lost reply, and what "exactly once" can and cannot mean.]

== The dual write and the outbox

When a service must change its database and also tell another system about it, there are two writes to two stores and no transaction that spans them. Write the order and then enqueue the job, and a crash between them leaves an order whose follow-up work is never done. Enqueue first, and a rollback leaves a job acting on an order that never existed. The *transactional outbox* pattern removes the second store from the transaction: the message is written to an outbox table in the same transaction as the business change, and a relay publishes it later, which means it may publish twice, so consumers must be idempotent.#src(7)

A job table in the application's database is an outbox. A job inserted in the same transaction as the order commits or rolls back with it. River's documentation calls this transactional enqueueing, and Oban and Que offer it too; a queue in Redis cannot, because Redis is the second store.#src(26, 17, 24)

#codefile("admission inside the application's transaction")[
```gleam
pog.transaction(db, fn(tx) {
  use _ <- result.try(orders.confirm(tx, order))
  grind.submit_in(jobs, tx, job.new(receipt(), order.id))
  |> result.map_error(ReceiptNotQueued)
})
```
]

#fig(fig-outbox(), caption: [Admission as an outbox. The job row and its receipt are written by statements inside the application's transaction; commit makes both durable, rollback makes both vanish. The job library sends no `BEGIN` or `COMMIT` of its own.])

Borrowing a transaction raises an ownership question. A library that opened its own transaction would lose atomicity; one that committed the caller's would commit business writes early. Grind's `submit_in` runs only its admission statements in the caller's transaction and leaves the commit to the caller. Its reply therefore means "staged", not "committed", and it requires `READ COMMITTED`, so that its statements see current commits.#src(33, 40)

== The lost reply and the receipt

Even a job system that owns its transaction faces an ambiguity at `COMMIT`: the server commits, the reply is lost, and the client cannot tell whether the job exists. Retrying blindly may insert a second job; giving up may lose one. The general answer is an *idempotency key*, a caller-chosen identifier that the server stores with the result of the first request. Stripe's API is the well-known example: it returns the saved response to retries with the same key, and rejects a reuse whose parameters differ.#src(13)

Grind applies this to every admission. Each submission carries a key, supplied or generated, and admission writes a durable *receipt* holding the key, a fingerprint of the command and the original decision. When a commit reply is lost, `submit` returns `CommitUnknown` with the pending command, and reconciliation reads the receipt that commit would have written. A missing receipt keeps the answer unknown, because the original transaction may still commit.#src(33, 40)

#fig(fig-reconcile(), caption: [Reconciling a lost admission reply. The commit happened, the reply did not arrive; the retained command lets the caller ask the database for the receipt instead of guessing.])

A receipt is not a uniqueness rule. Uniqueness asks whether equivalent work already occupies a key; a receipt asks whether this exact command already happened. Grind keeps the two apart, because a lost reply and a duplicate request are different problems.#src(33)

== Three orders of two steps

A worker that performs an effect must also record that it did, and a crash can fall between the two steps. *At most once* records first, so a crash loses the effect. *At least once* records last, so a crash leaves the job to be delivered again and the effect repeats; Confluent's Kafka documentation defines it as messages "never lost, but they may be delivered more than once".#src(14) *Exactly once* requires the effect and the record to share a transaction, which Kafka achieves by storing a consumer's position together with its output.#src(14) When the effect is a charge at a payment provider, that is impossible.

#fig(fig-delivery(), caption: [Delivery guarantees as an ordering. A crash between the two steps loses the effect if the acknowledgement came first and repeats it if the acknowledgement came last. Effectively-once delivery is at-least-once delivery whose repeats the receiver absorbs.])

Saltzer, Reed and Clark gave this its general form in 1984. A function such as reliable delivery "can completely and correctly be implemented only with the knowledge and help of the application standing at the end points"; a lower layer can offer only an incomplete version, as a performance enhancement.#src(9) A job queue is such a lower layer. Pat Helland drew the practical consequence in 2007: because consuming a message is not coupled to the durable update except through the application, most systems use at-least-once messaging, and processing that is not naturally idempotent must remember "in some fashion that the message has been processed".#src(10) In practice the memory is a key the provider enforces; Marc Brooker notes that APIs with side effects are not safe to retry unless they provide idempotency.#src(8)

Grind lists exactly-once external effects as a non-goal, and its README says plainly that receipts deduplicate the admission command, not a provider call.#src(33, 32) Its ordinary delivery is at least once. What sets it apart is what it does at the moment an at-least-once system would redeliver: chapter 6.

#pullquote[A queue can promise to try. Only the receiver can promise that trying twice is harmless.]

// ═════════════════════════════════════════════════════════════
= Leases and Fences
// ═════════════════════════════════════════════════════════════

#opening[A worker that claims a job may die, hang or lose its network, and from the database's side all three look the same: silence. Job systems need a rule for when silence ends a claim, and a second rule that stops the silent worker from writing if it wakes up. The first is a lease; the second is a fence.]

== Leases

Gray and Cheriton introduced leases in 1989: "a lease is a contract that gives its holder specified rights over property for a limited period of time".#src(11) Because the right lapses on its own, a server can recover from a crashed or unreachable holder by waiting out the term. In a job queue a claim is a lease on a job row; the worker must renew it to keep going, and the renewal is the heartbeat.

Systems differ widely in how long they wait. Oban's Lifeline rescues jobs that have been executing for an hour by default, judging only by elapsed time.#src(19) River's rescuer also defaults to an hour.#src(28) Faktory reserves a job for 30 minutes and requeues it if it is not acknowledged.#src(31) Open-source Sidekiq removes a job from Redis when it fetches it, so a crash during processing loses it.#src(29) Grind's lease is 30 seconds, renewed every 10 seconds. Renewal is kept apart from the rest of the work, so that a busy system does not fail to renew its own healthy leases and declare them dead.#src(33)

== The paused writer

Expiry solves the dead worker, not the slow one. A worker paused by garbage collection, a suspended virtual machine or a network partition can see its lease lapse, resume, and write after another worker has taken over. Martin Kleppmann's analysis of distributed locking shows that checking the lease just before writing cannot fix this, because the pause can fall between the check and the write. His remedy is a *fencing token*: a number that increases with every grant, sent with every write, which the storage refuses if it has seen a newer one.#src(12)

#fig(fig-stale-writer(), caption: [A paused writer meets a fence. Node A's lease lapses while it is paused, and recovery moves the job on under a new epoch. When A wakes and acknowledges under the old epoch, its update matches no row.])

Grind's fencing token is the *attempt fence*: the job, a fresh attempt identifier and epoch on every claim, the owner including the runtime's incarnation, and a lease checked against the database's clock.#src(34) The check is part of the `WHERE` clause of every write Grind makes for the attempt, its renewals and its acknowledgement, so it happens inside the write, where no pause can separate the two. A write that matches no row had no authority, whatever the process believed. The retry counter is deliberately not part of the fence: it can be refunded and repeat, so it can never prove ownership.#src(33)

#fig(fig-fence(), caption: [The anatomy of an attempt fence. Every write Grind makes for the attempt is conditional on all four facts, evaluated by the database in the statement that writes.])

The same discipline governs the acknowledgement. A handler's return value is only a proposal; the job's outcome is whatever the fenced acknowledgement commits. If the acknowledgement fails or its reply is lost, Grind retries the same acknowledgement, never the handler, and a receipt lets a retry find the result of an earlier commit.#src(33)

The fence covers only Grind's own record of the attempt. A handler's queries through `worker.connection` commit on their own, so a stale handler's writes to application tables still land; its effects need their own idempotency or fencing.#src(39) When a renewal finds that its lease is gone, Grind stops the handler, since its acknowledgement can no longer commit. That narrows the window in which two attempts of one job run at once without closing it: a node cut off from the database cannot learn that its lease has lapsed.#src(33)

#keyidea[A lease says when a claim ends. A fence makes sure a claim that has ended cannot write. Retry the write, never the work.]

// ═════════════════════════════════════════════════════════════
= Retries, Backoff and Jitter
// ═════════════════════════════════════════════════════════════

#opening[Retrying is the cheapest form of fault tolerance and the most dangerous. A retry that comes too soon finds the same broken dependency; retries that every failed job makes at once create the overload they were meant to wait out. The field converged on exponential backoff with randomness. The interesting question for a job system is what counts as a failure worth retrying.]

== Why backoff, and why jitter

Marc Brooker's account of retries at AWS describes two hazards. Retries multiply across layers, and his example reaches a 243-fold increase in load on a struggling database. And synchronised retries collide. Exponential backoff spaces attempts further apart each time, up to a cap, and jitter "adds some amount of randomness to the backoff to spread the retries around in time".#src(8) A job queue is a natural home for both: its retries are asynchronous, so long delays cost no caller any waiting, and when a dependency fails many jobs fail together.

#fig(chart-backoff(), caption: [Default retry delays by failed attempt, on a logarithmic scale, random terms omitted except Grind's ten percent band. Grind doubles from 15 seconds to a one-day cap; River's and Sidekiq's quartic schedules start lower and pass Grind's cap near the eighteenth failure.])

The defaults differ in shape, not in spirit. Grind waits 15 seconds after the first failure, doubling to a cap of one day, with up to ten percent jitter, over 20 attempts.#src(33, 39) Oban's default is exponential with a 15-second padding and a little jitter, also over 20 attempts.#src(18) River backs off by the fourth power of the attempt number in seconds, over 25 attempts.#src(27) Sidekiq retries 25 times over about 20 days with a quartic delay plus a random term.#src(30)

== Failures, snoozes and crashes

Not every unsuccessful run is a failure. A handler that hits a rate limit knows the job cannot run yet; spending the retry budget on it would be wrong. Oban's `{:snooze, period}` return and Grind's `Snoozed` response reschedule the job without consuming an attempt.#src(18, 39)

Crashes are the consequential case. In Oban, an unhandled exception, exit or throw fails the job and follows the same retry rules as an error return.#src(18) In Grind a crash is not a failed attempt. A handler that returns an error has said what happened; a handler that panics has stopped without saying, perhaps after its effect. Retrying it would repeat the effect, so Grind treats the crash as an *abandonment*, like a node that died, and applies the worker's abandonment policy instead of its retry policy.#src(37, 39)

#codefile("a worker's retry and abandonment policies")[
```gleam
worker.new("mail.send", input:, output:, perform: send)
|> worker.with_retry_policy(fn(error, attempt) {
  case error {
    InvalidAddress -> worker.DoNotRetry
    ProviderDown -> worker.RetryAfter(worker.default_backoff(attempt))
  }
})
|> worker.with_abandonment(
  worker.ReplayAfterLeaseExpiry(max_replays: 2),
)
```
]

The retry policy sees the typed error and decides whether and when to try again. The abandonment policy decides what follows an attempt that ended without an answer. The default holds the job for a decision; `ReplayAfterLeaseExpiry` runs it again after its lease expires, a bounded number of times, and suits handlers that are idempotent by construction, such as this mail sender behind a provider that deduplicates.#src(39)

#antipattern(
  [Letting a handler crash on a transient error, with `let assert` on a provider call, and expecting the job system to retry it as Oban or Sidekiq would.],
  [In Grind the crash is an abandonment. Under the default policy the job stops in `uncertain` and waits for a decision; it is not retried on the backoff schedule.#src(39, 37)],
  [Return an error for a failure that is safe to retry, and reserve crashes for defects.],
)

// ═════════════════════════════════════════════════════════════
= Uncertain Effects
// ═════════════════════════════════════════════════════════════

#opening[When an attempt ends without an acknowledgement, the job system knows the handler started and does not know what it did. Most systems resolve the doubt by running the handler again and asking it to be idempotent. Grind's default refuses to resolve it at all. This chapter explains that choice and the mechanism that makes it practical: a decision declared on the worker and recorded in the application's own transaction.]

== Abandoned attempts

An attempt is *abandoned* when it ends without the handler's acknowledgement. Its lease expired, because the node died or lost the database; its handler ran past the worker's timeout; or its handler crashed. In none of these cases can the job system tell whether the effect happened: the handler may have charged the card and died before returning, or died before sending the request. Grind's glossary is precise: an uncertain effect is evidence that an attempt may have performed an effect whose outcome is unknown, "not evidence of failure or permission to retry".#src(34)

#fig(fig-crash-paths(), caption: [The same crash under two recovery philosophies. Oban's Lifeline returns an old executing job to `available`, and the effect may run twice; Grind holds the job `uncertain` and runs the handler again only after an attributed decision.])

The comparison with the reference implementation is the point of the design, and Grind's oracle records it as a deliberate difference: Grind holds an abandoned attempt uncertain and replays only after an attributed decision, while Oban's Lifeline rescues it.#src(35) Lifeline moves a rescued job back to `available`, or to `discarded` once its attempts are exhausted.#src(19) River's rescuer requeues or discards in the same way, and GoodJob retries jobs interrupted by a crash and asks that external effects be idempotent.#src(28, 25) None of these is wrong. Each chooses at-least-once delivery and places the burden of idempotency on the handler. Grind places the burden on a decision, and makes replay something a worker opts into.

#pullquote[An uncertain job is not a failed job. It is a question the job system has no authority to answer.]

== Who decides

An uncertain job leaves that state only through an attributed decision: confirm success with an output, confirm failure with an error, or authorise a replay.#src(33) The first form is operator resolution: a person investigates the provider's records and resolves the job through an administrative call that records who decided, why, and under which identity, so that a repeated command is recognised. The record is evidence, not authorisation; the application owns permissions.#src(33)

Operator resolution alone failed in practice. The first production consumer held an agent job uncertain after two node restarts and never reconciled it, because nothing told the application the job needed a decision; the only signals were a best-effort event and a list query that had to be remembered and polled.#src(36) Grind's answer is the *declared settlement*: the worker that defines the job also declares how its abandoned jobs are decided.

#codefile("declaring a settlement on the worker")[
```gleam
worker.new("agent.run", input:, output:, perform: run_agent)
|> worker.with_settlement(fn(tx, held) {
  use Nil <- result.try(record_notice(tx, abandoned.job_id(held)))
  case abandoned.cause(held), abandoned.try_number(held) {
    _, n if n > 5 -> Ok(worker.LeaveUncertain("ask a person"))
    abandoned.HandlerCrashed, _ ->
      Ok(worker.ConfirmFailure("crashed"))
    _, _ -> Ok(worker.LeaveUncertain("check the provider"))
  }
})
```
]

The function receives an open transaction and the abandoned job, which carries its typed input, the cause, the number of tries so far and whether a cancellation is pending. It returns one of the three decisions, or leaves the job for a person, or returns an error to be asked again later.#src(39)

== How a settlement runs

Three ideas make the hand-over reliable.

- *A durable mark.* When Grind holds a job uncertain because an attempt was abandoned, it writes a mark on the job naming that attempt and a due time. Because the mark is in the row rather than in a process, the hand-over survives restarts, and because it names the attempt, a later claim or resolution retires it without any extra write.#src(36)
- *Take, then try.* A settlement first commits a statement that moves the job's due time later, and only then runs the function. A crash or a lost connection during the try leaves the job due later rather than at once, so one failing job cannot starve the rest; the delay doubles with each try.#src(36, 33)
- *One transaction.* The function's own writes, the attributed decision and the change to the job commit together or not at all. If an operator and a settlement race, the first to commit decides.#src(36, 33)

#fig(fig-settlement-tx(), caption: [What one settlement try commits. Grind's checks, the application's writes, an optional follow-up job and the attributed decision share one transaction; any failure inside it leaves the job uncertain and due again. A replay authorised while a cancellation is pending is declined instead: its writes roll back and the job waits for an operator, with no further try.])

The function may run more than once for one abandonment, so it must make only database writes. An effect that should happen after the decision, a notification or an outside call, is a follow-up job admitted in the same transaction: it commits with the decision and then runs with a job's ordinary at-least-once delivery. The design weighed an after-commit hook instead and rejected it: an in-process hook is lost if the node dies between commit and call, and a durable one would be a second delivery mechanism inside the job runner, duplicating what a job already is.#src(36)

#antipattern(
  [Calling the payment provider or sending mail inside a settlement function.],
  [The function runs while the job is locked, inside a bounded transaction, and repeats with every try. An external call in it can run many times for one abandonment.#src(36)],
  [Write only to the database. Submit a follow-up job for effects after the decision, or a checker job for slow lookups, and leave the job uncertain until the checker resolves it.],
)

A settlement cannot see everything. An expired lease does not prove the handler stopped: a node cut off from the database may still be running it, so the function receives the time the job was held and can choose to wait.#src(36) And a handler that itself reports `Uncertain` is not handed to the settlement at all, because it has already said that a person must look.#src(36) For those jobs, Grind's README still prescribes a periodic sweep of the uncertain listing.#src(32)

#keyidea[Grind marks the uncertain job, hands it to the worker's declared settlement, and records the decision with the application's own writes in one transaction. It never makes the decision itself.]

// ═════════════════════════════════════════════════════════════
= Operating a Job Queue
// ═════════════════════════════════════════════════════════════

#opening[A job queue in production is judged less by its happy path than by what operators can see and do when work goes wrong. This chapter covers the operational concepts that remain: cancelling running work, scheduling and the clock, and retention, which looks like housekeeping and is in fact part of the correctness contract.]

== Cancellation is a request

A job that has not started can be cancelled by changing its state. A running one can only be asked to stop, because stopping a process does not retract what it already sent. Grind records the intent and tells the handler through a signal it may watch; the outcome becomes `Cancelled` unless the handler finishes first.#src(40) A committed `Cancelled` is therefore not proof that no effect happened.#src(33)

When cancellation meets uncertainty, Grind keeps both facts. An uncertain job that is cancelled stays uncertain, with its evidence, and the pending cancellation forbids a replay; only a confirmation can settle it.#src(38)

== Scheduling and the clock

A delayed job carries an availability time, and the subtle part is whose clock measures it. Application nodes disagree slightly about the time, so Grind resolves relative delays against the database clock at admission, and compares leases and retention cutoffs with the database clock as well.#src(33) An availability time is a lower bound: the claim also waits for a poll, a free slot and a node that runs the queue.

Recurring schedules descend from the Unix `cron` daemon, whose crontab format POSIX specifies as five fields, minute, hour, day of month, month and day of week.#src(15) Job systems add a problem `cron` never had: several nodes running the same schedule. Oban runs its Cron plugin only on the node elected leader by `Oban.Peer`.#src(22, 21) GoodJob lets any process enqueue and relies on a unique index so that only one job exists per interval.#src(25) Grind has no recurring schedules today; an application runs its own scheduler, keyed by the scheduled slot.#src(32)

== Retention ends recovery

Finished jobs must eventually be deleted, and how long they live decides what can still be recovered. Every receipt, every reconciliation of a lost reply and every uniqueness key that lasts "while retained" ends when the job row is pruned. After that, a retry under the same key is indistinguishable from a new request.#src(33) Grind keeps finished jobs seven days by default; uncertain jobs are never finished and so never pruned, which keeps the evidence an operator or settlement needs.#src(33)

#fig(fig-retention(), caption: [What lives as long as a finished job row. Receipts, reconciliation and retained uniqueness end at pruning; an uncertain job is never pruned; the application's own ledger keeps its own retention.])

Defaults reflect what the rows are for: Oban prunes finished jobs after 60 seconds, River completed and cancelled jobs after 24 hours and discarded ones after seven days, GoodJob finished jobs after 14 days.#src(20, 28, 25) Grind's long window follows from its receipts, and deduplication or audit history that must outlive it belongs in an application-owned record.#src(32) Its pruner also shows how `SKIP LOCKED` replaces coordination: where Oban runs some maintenance only on an elected leader, every Grind node may prune, and concurrent pruners skip each other's rows.#src(21, 33)

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Durable Rows as Authority]
// ═════════════════════════════════════════════════════════════

#opening[The concepts in this booklet look like a list of features: transactional admission, receipts, leases, fences, retries, uncertainty, settlement, retention. Underneath, a job system built on a database answers one question again and again: what do the durable rows prove? Grind's design states the principle directly: an event, a returned handler value or an elapsed timeout cannot establish a committed job outcome.#src(33)]

Each concept answers a lost reply or a silent worker by reading a row instead of guessing. A lost admission reply is reconciled against its receipt. A paused worker is stopped by a fence in the statement that writes. A lost acknowledgement is reconciled against its own receipt. And when no row records what an attempt did, Grind says so, and holds the job until someone with knowledge of the outside world decides.

#block(above: 1.4em, below: 1.4em, breakable: false)[
  #align(center, text(font: sans, size: 6.9pt, fill: slate)[How the systems in this booklet answer the recurring questions, by default.])
  #v(0.2em)
  #table(
    columns: (14%, 1fr, 1fr, 1fr),
    table.header[System][Storage and claim][Silent worker][Crash in a handler],
    [Grind], [PostgreSQL; `SKIP LOCKED`; polling#src(33)], [30 s lease, fenced; held `uncertain`#src(33)], [Abandonment; held `uncertain`#src(37)],
    [Oban], [PostgreSQL; `SKIP LOCKED`; `LISTEN/NOTIFY`#src(16, 23)], [Rescued after 1 h#src(19)], [Failed attempt; retried#src(18)],
    [River], [PostgreSQL; transactional enqueue#src(26)], [Rescued after 1 h#src(28)], [—],
    [GoodJob], [PostgreSQL; advisory locks#src(25)], [Retried after interruption#src(25)], [Not retried unless configured#src(25)],
    [Que], [PostgreSQL; advisory locks#src(24)], [Available at once to others#src(24)], [—],
    [Sidekiq], [Redis; removed on fetch (OSS)#src(29)], [Lost (OSS)#src(29)], [Retried 25 times#src(30)],
    [Faktory], [Work server#src(31)], [Requeued after 30 min#src(31)], [Retried with backoff#src(31)],
  )
]

The PostgreSQL family shares transactional admission, which removes the dual write; the systems differ mostly in what they do with silence. Most treat silence as a reason to try again and ask handlers to be idempotent. Grind treats it as a question, holds the job until it is answered, and gives the worker a place to declare the answer, inside a transaction with the application's own records. That costs attention: uncertain jobs need a settlement or an operator. What it buys is the guarantee that a handler which may already have acted is never run a second time without a decision. For notifications that is often more caution than needed, and replay exists for them. For payments, agent runs and anything else whose repetition costs money or trust, it is the right default.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–31 are specifications, papers, documentation and source code of other systems. Entries 32–40 are Grind's own README, design documents, decision records and public modules; bracketed numbers in the text, such as #src(33), point to them.
]

#let works = (
  ("SELECT — The Locking Clause", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/sql-select.html#SQL-FOR-UPDATE-SHARE"),
  ("Release 9.5 — SKIP LOCKED", "PostgreSQL Documentation", "https://www.postgresql.org/docs/9.5/release-9-5.html"),
  ("NOTIFY", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/sql-notify.html"),
  ("Routine Vacuuming", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/routine-vacuuming.html"),
  ("Explicit Locking — Row-Level Locks and Advisory Locks", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/explicit-locking.html"),
  ("Postgres Job Queues & Failure By MVCC (2015)", "Brandur Leach", "https://brandur.org/postgres-queues"),
  ("Pattern: Transactional outbox", "Chris Richardson, microservices.io", "https://microservices.io/patterns/data/transactional-outbox.html"),
  ("Timeouts, retries, and backoff with jitter (2019)", "Marc Brooker, Amazon Builders' Library", "https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter"),
  ("End-to-End Arguments in System Design", "Saltzer, Reed, Clark · ACM TOCS 2(4), 1984", "https://web.mit.edu/Saltzer/www/publications/endtoend/endtoend.pdf"),
  ("Life beyond Distributed Transactions: an Apostate's Opinion", "Pat Helland · CIDR 2007", "https://www.cidrdb.org/cidr2007/papers/cidr07p15.pdf"),
  ("Leases: An Efficient Fault-Tolerant Mechanism for Distributed File Cache Consistency", "Gray, Cheriton · SOSP 1989", "https://courses.cs.duke.edu/spring15/cps210/readings/leases-sosp89.pdf"),
  ("How to do distributed locking (2016)", "Martin Kleppmann", "https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html"),
  ("Idempotent requests", "Stripe API Reference", "https://docs.stripe.com/api/idempotent_requests"),
  ("Kafka Message Delivery Guarantees", "Confluent Documentation", "https://docs.confluent.io/kafka/design/delivery-semantics.html"),
  ("crontab", "POSIX.1-2017, The Open Group", "https://pubs.opengroup.org/onlinepubs/9699919799/utilities/crontab.html"),
  ("Oban.Engines.Basic (source, v2.24.1)", "oban-bg/oban on GitHub", "https://github.com/oban-bg/oban/blob/64b8481e5383f6bc46b7a5284e4ced3202dec9d5/lib/oban/engines/basic.ex"),
  ("Oban", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.html"),
  ("Oban.Worker", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Worker.html"),
  ("Oban.Lifeline", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Lifeline.html"),
  ("Oban.Pruner", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Pruner.html"),
  ("Oban.Peer", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Peer.html"),
  ("Oban.Cron", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Cron.html"),
  ("Oban.Notifiers.Postgres", "HexDocs (Oban)", "https://oban.hexdocs.pm/Oban.Notifiers.Postgres.html"),
  ("Que README", "que-rb/que on GitHub", "https://github.com/que-rb/que"),
  ("GoodJob README", "bensheldon/good_job on GitHub", "https://github.com/bensheldon/good_job"),
  ("Transactional enqueueing", "River Documentation", "https://riverqueue.com/docs/transactional-enqueueing"),
  ("Job retries", "River Documentation", "https://riverqueue.com/docs/job-retries"),
  ("Maintenance services — Rescuer and job cleaner", "River Documentation", "https://riverqueue.com/docs/maintenance-services"),
  ("Reliability", "Sidekiq Wiki", "https://github.com/sidekiq/sidekiq/wiki/Reliability"),
  ("Error Handling — Automatic job retry", "Sidekiq Wiki", "https://github.com/sidekiq/sidekiq/wiki/Error-Handling"),
  ("Faktory README", "contribsys/faktory on GitHub", "https://github.com/contribsys/faktory"),
  ("Grind README", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/README.md"),
  ("Durable jobs — design and operating contracts", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/docs/design/design.typ"),
  ("Durable jobs — context vocabulary", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/docs/design/CONTEXT.typ"),
  ("Oracle", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/docs/ORACLE.md"),
  ("Declare the settlement of abandoned jobs on the worker", "gleam-dream/grind decision record", "https://github.com/gleam-dream/grind/blob/main/docs/adr/0021-declare-the-settlement-of-abandoned-jobs-on-the-worker.md"),
  ("Hold a crashed handler's job uncertain at once", "gleam-dream/grind decision record", "https://github.com/gleam-dream/grind/blob/main/docs/adr/0022-hold-a-crashed-handlers-job-uncertain-at-once.md"),
  ("Preserve effect uncertainty independently of cancellation", "gleam-dream/grind decision record", "https://github.com/gleam-dream/grind/blob/main/docs/adr/0012-preserve-uncertainty-through-cancellation.md"),
  ("grind/worker (source and documentation)", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/src/grind/worker.gleam"),
  ("grind (source and documentation)", "gleam-dream/grind on GitHub", "https://github.com/gleam-dream/grind/blob/main/src/grind.gleam"),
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
