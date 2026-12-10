#import "../shared/theme.typ": *
#import "figures.typ": *
#import "works.typ": works, sk, keys

#show: book.with(
  title: "Deciding Once: Human Oversight and the Release of a Model's Output",
  short-title: "Deciding Once")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 18mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · decisions · decisions_otp · decisions_postgres", fill: gold, size: 6.5pt, tracking: 0.3em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Deciding\ Once]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Human oversight, append-only records\ and the release of a model's output]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Recommendation · Policy · Verdict · Release · Record", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on decision points", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Deciding Once]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Recommenders, deciders, ledgers, and the\ discipline of releasing an output at most once]
    #v(12mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam, taken from the compiled usage examples of `gleam-dream/decisions`.\
    Library facts are checked against `decisions` 0.7, `decisions_otp` 0.7, `decisions_postgres` 0.8 and `decisions_fabric` 0.5.])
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
= The Decision Point
// ═════════════════════════════════════════════════════════════

#opening[A model can draft a reply to a customer, propose a refund, read a patient's details out of a conversation or choose which build to promote. Each output is cheap to produce and expensive to get wrong once it reaches the world. Somewhere between the model's answer and the effect there has to be a place where the system decides: let this one through, ask a person about that one, and remember afterwards who decided what, on which information. This booklet is about that place, the ideas it rests on, and the Gleam library Decisions, which is built around it.]

== From an Output to an Effect

The naive version of a model-driven action has two steps: the model returns an output and the code acts on it. Nobody can say afterwards whether a person looked first, which rule let it through, or what the model had read. The usual repair is an approval flag — a row with a `status` column that a person flips to `approved` and a worker then acts on — and it fails in instructive ways. Two workers can both see `approved` and both pay. The person may have approved an amount someone edited a minute later. A rule change ("refunds under 100.00 need no approval") is a deploy. A deadline is enforced by whichever cron job happens to run. And the row is overwritten as it moves, so the history the system could learn from is gone.

A *decision point* is the disciplined version: a place where a recommender proposes an output, a policy either proceeds or asks a person, the person approves, rejects or corrects, and the final output reaches a gated tool at most once, with everything kept as an append-only record#sk("readme", "design").

#fig(fig-point(), caption: [The anatomy of a decision point. A recommender proposes; a versioned policy proceeds or asks a person; the final output reaches the gated tool, and through it the world, at most once. Every step appends to one record.])

== Separating the Recommender from the Decider

The design keeps four roles apart. The *recommender* proposes: a rule, a classifier, one model call, an agent, or a person acting on their own authority, each identified with a version so its track record can be measured. The *policy* decides whether a person is needed. The *validator* gives a verdict: approve, reject, or correct with an output of the same type. The *gated tool* performs the effect, and accepts only an output the decision point has released.

The separation is old. Clark and Wilson's 1987 model of commercial integrity required that a person who can create or certify a transaction may not also execute it, and that every certified transformation write to an append-only log#sk("cw"). Saltzer and Schroeder called the idea separation of privilege: a mechanism "that requires two keys to unlock it" is more robust than one key#sk("saltzer"). A decision point applies it to a machine: the model holds one key, and the policy or a person holds the other.

== Oversight as a Requirement, Autonomy as a Ladder

For high-risk AI systems, European law now asks for both halves. Article 12 of the AI Act requires that such systems allow "the automatic recording of events (logs) over the lifetime of the system"; Article 14 requires that overseers can stay aware of automation bias, disregard, override or reverse an output, and interrupt the system#sk("aiact"). A library cannot make a deployment compliant, but it can provide the mechanics these articles presuppose: a person who can override, a record of who did, and an effect that cannot happen behind their back.

Human-factors research had mapped the territory long before. Thomas Sheridan's scale of automation runs from a computer that "suggests one" alternative, through one that "executes that suggestion if the human approves" and one that "allows the human a restricted time to veto before automatic execution", to one that acts and informs the human only if asked#sk("loa"). The right rung differs per decision, and it changes as a model earns or loses trust.

#fig(fig-ladder(), caption: [Sheridan's levels of automation beside the closest policy outcomes in Decisions. Sampling selects occurrences for review; it does not inform anyone, so level seven's notice is the application's. A decision point climbs or descends by publishing a new policy version; the record it writes is the same at every rung.])

The distinctive move in Decisions is to treat the ladder as data. The same point can start with every refund asked of `finance`, move to "small refunds the classifier is sure of proceed, one in ten sampled for review", then to "proceed with a thirty-minute undo window", and be demoted again, by publishing policy versions rather than deploying code#sk("readme", "a13").

== Where Decision Points Appear

The use cases share a shape: an output that is useful most of the time, harmful some of the time, and acted on outside the model. Refunding a fee, paying a partner, registering a patient from a chat, publishing a reply, moderating posts at volume, promoting a build. In each, most cases can go through automatically once the system has evidence, and the rest need a named person, a deadline and a record. The Oversight applications that exercise the library are of exactly these kinds: patient registration on PostgreSQL, a payout desk driven by an agent, and moderation at volume with no database at all#sk("readme").


// ═════════════════════════════════════════════════════════════
= A Ledger, Not a Status Column
// ═════════════════════════════════════════════════════════════

#opening[An occurrence of a decision can wait for days: a refund sits in a queue over a weekend, a payout is held in case finance wants it back. Where does such a thing live while it waits, and how does the system know what happened to it? The answer Decisions gives is the accountant's: as a ledger of entries that are only ever appended, from which every status is derived.]

== Event Sourcing and the Fold

Each occurrence is a sequence of numbered entries — `expected`, `recommended`, `policy_applied`, `opened`, `decided`, `released`, `effected` and so on — and its status is computed by folding them in order; every record begins with the expectation that a recommendation will come#sk("a1", "a98"). The pattern is *event sourcing*: storing "all changes to application state … as a sequence of events", so that the log can "reconstruct past states"#sk("es"). Pat Helland's version is the ledger: "Accountants don't use erasers or they go to jail"; corrections are new entries, and "the truth is the log"#sk("immut").


Because entries are numbered without gaps and their times never decrease, the record as known at any earlier time is a prefix of the record now. Three consequences make the ledger worth its cost. History is never lost: a correction keeps both amounts. Time travel is free: "what did we know at T?" is a fold of a prefix, the question SQL:2011's system-versioned tables answer for a whole database#sk("sql2011"). And an entry that is illegal from the current status simply does not change it, so nothing can alter an outcome after it settles#sk("design"). In PostgreSQL the append-only rule is enforced by the database as well: a trigger refuses updates and deletes on the entries#sk("pg").

== Derived State Decides Nothing

Folding every record for every queue read would be slow, so the store keeps a *head* beside each record — status, the sets it waits for, when it is next due, who may not decide it — written with every append#sk("design"). The design states the rule that keeps such caches honest: "The record is the only authority." A head, a queue row, a pending wake-up or a notification is derived from the record and "none of them decides an outcome"#sk("design"). Every action loads and locks the record itself; derived state only routes work and draws screens.

On the BEAM the tempting alternative is a process per occurrence, such as a `gen_statem` with its built-in state and timeouts#sk("statem"), and workflow engines do the same at larger scale, parking a durable workflow on a signal or callback token until a person answers#sk("sfn"). Decisions keeps no occurrence in a process: a process would be a second copy of the truth that must forget whatever a rolled-back transaction undid, and one with a lifetime of days to manage#sk("a2").

== The Lifecycle

#fig(fig-lifecycle(), caption: [The lifecycle of an occurrence. `pending` lasts until a recommendation arrives or the expectation ends expired: it lapses at its deadline, a newer event supersedes it, the application abandons it, or its last try fails and it gives up. `accepted` lasts only inside the action that reached it, which always ends it as held, released or refused. A held output expires only by a superseding event. `rejected`, `released`, `refused`, `withdrawn` and `expired` are settled.])

Workflow standards describe similar lifecycles. OASIS WS-HumanTask (2010) moves a task through `Created`, `Ready`, `Reserved` and `InProgress` to a final state, distinguishes *potential owners* from *excluded owners* who "cannot become an actual or potential owner", and attaches deadlines that trigger escalations#sk("humantask"). Two differences matter. Decisions has no `Reserved`: nobody claims an occurrence, because a claim is a lock held while a person thinks. And the lifecycle does not stop at "approved": the release of the effect is a state of the occurrence, reached in the same transaction as the acceptance. Leaving that step outside the lifecycle is where the approval-flag design goes wrong.

#keyidea[The status of an occurrence is a fold of its entries. Anything else that says where it stands is derived from the record and decides nothing.]

// ═════════════════════════════════════════════════════════════
= Policy as Versioned Data
// ═════════════════════════════════════════════════════════════

#opening[Whether a person must look at an output is a judgment about risk, and judgments change. If that judgment is code, each change is a deploy, and nobody can later say which rule applied to last Tuesday's refund. Decisions makes it data: a versioned value of rules over declared facts, recorded on every occurrence it touches, and safe when a fact is missing.]

== Rules over Declared Facts

A policy is a version, an ordered list of rules, and a default saying whom to ask. Each rule is a condition and an outcome: *proceed* (optionally sampled for later review, optionally held for an undo window), *ask* a set of validators, *consult* another decision point first, or *deny*, which rejects the output for a stated reason. Conditions read only *facts* the point declares — computed from the output, reported by the recommender beside it, or returned by a consulted point — and the recommender itself#sk("a13", "a60", "a78"). The four-eyes policy from the library's examples shows the shape:

#block(breakable: false)[#codefile("examples/usage/src/decisions_usage/four_eyes.gleam")[
```gleam
pub fn policy() -> policy.Policy {
  let large = policy.at_least(clinic.amount(), 10_000.0)
  clinic.well_formed(policy.new(
    version: 1,
    rules: [
      When(
        policy.All([large, policy.waited(240)]),
        Ask(Several(
          2,
          Either([
            SomeoneElseHolding("finance"),
            AnyoneHolding("managers"),
          ]),
        )),
      ),
      When(large, Ask(Several(2, SomeoneElseHolding("finance")))),
    ],
    otherwise: SomeoneElseHolding("finance"),
  ))
}
```
]]

Being data buys three things. Publishing a version is a write, and every decision records the version that made it. A policy can be checked against the point before use: one that reads an undeclared fact, such as a misspelt `"ammount"` that would silently never match, is refused#sk("a13"). And each fact has exactly one source, so a model cannot report a fact that is meant to come from an independent check and thereby stand in for it#sk("a60").

== What Is Unknown Never Proceeds

The most consequential rule concerns missing facts. A condition is true, false or *unknown*; it is unknown when a fact it compares is absent or of the wrong type. Rules are read in order and the first that holds decides, but an unknown condition stops the reading and the policy asks its default, which is always a person#sk("a59").

#fig(fig-unknown(), caption: [One policy, three recommendations. A risk score of 0.7 is asked and 0.2 proceeds. An absent score makes the first rule unknown, which stops the reading and asks a person. Under the naive reading the absent score merely fails to match and the output is released with no person, and the log shows an ordinary automatic decision.])

This is Saltzer and Schroeder's principle of fail-safe defaults — "base access decisions on permission rather than exclusion"#sk("saltzer") — applied to autonomy. Policy languages differ on it. XACML's first-applicable algorithm evaluates rules in order and, if an error occurs, "the evaluation SHALL halt" with the result `Indeterminate`#sk("xacml"), the same shape as Decisions. Cedar skips a policy whose evaluation errors and names it in the response's diagnostics#sk("cedar"). A skipped `permit` falls through to default deny, but a skipped `forbid` lets a matching `permit` allow the request, so an application that must fail closed inspects the diagnostics and rejects the request itself. In a policy whose later rules proceed, skipping is exactly the silent bypass above.

== Escalation and Time

A policy can read how long an occurrence has waited, so escalation is data too: the example above lets managers give the second approval after four hours, and the point's validity expires it after a day. A trigger can bound the decision too: an expectation carries a deadline by which a recommendation must exist and, optionally, one no earlier by which the decision must be made, and the earliest bound applies#sk("a93"). When a policy is applied, its *timeline* of later steps is written on the record. Job queues deliver wake-ups at least once, sometimes early and sometimes late, so the governing principle is that *time and the record decide, never the delivery of a job*: each action compares the store's clock with the times on the record, a late wake-up applies the step that is due, and a verdict after the deadline is refused even before the expiry wake-up arrives#sk("a8"). A wake-up only prompts the desk to look.


== Sampling and the Undo Window

Two tools sit between asking everyone and asking no one. *Sampling* releases at once and marks about _n_ in a hundred released occurrences for review after the fact. The choice is a hash of the occurrence id, so the same occurrence is always sampled or never and a replay samples alike; a cryptographic hash keeps the share honest over sequential ids, where a short hash sampled far from the stated share#sk("a32"). The *undo window* is Sheridan's level six: the output is accepted and held, and named people may withdraw it until the window closes by the store clock. The window belongs to the policy outcome, because how long to wait is a judgment about autonomy like the threshold itself#sk("readme").


// ═════════════════════════════════════════════════════════════
= Who Decides, and on What
// ═════════════════════════════════════════════════════════════

#opening["Two people must approve a large refund" sounds like a counter. It is not. The two must be different people, neither of them the requester; they must approve the same amount; and "two from finance, or one senior" must not quietly become "one from finance". A verdict is also worth exactly as much as what its giver was shown. This chapter covers both: the arithmetic of separation of duties, and binding a verdict to its evidence.]

== Separation of Duties as Eligibility

Decisions expresses who may decide with four forms, and evaluates an *either* per alternative: "two from finance, or one senior" accepts on two finance approvals or one from the head of finance, never on one finance approval, as a naive count across alternatives would. The forms are: *anyone holding* a decision set; *someone else holding* it, excluding the requester; *several* different approvers each admitted by an inner form; and *either* of several alternatives#sk("core"). The sets a validator held are recorded with each verdict, because membership changes over time and a past approval must be judged by the authority its giver had then#sk("readme").


Two further rules close the ways one person can act as two. Under *several*, someone who approved the output that stands may not approve again, nor reject or correct it, since that would let one person both count toward and veto the same output#sk("a12"). And a correction replaces the output that stands, so approvals of the earlier output stop counting and a corrected four-eyes amount needs two fresh approvals. Code review has the same rule: GitHub's protected branches can dismiss stale approvals when new commits are pushed, and require that the latest push be approved by someone other than its author#sk("github"). A correction is a new push.

The queue applies the same rule as the decision: the head lists who may not decide an occurrence, and every queue leaves the card out for them — WS-HumanTask's *excluded owners*, computed from the record rather than assigned#sk("readme", "humantask").

== A Verdict Is Bound to What Was Shown

Opening a card records a *showing* in the record, and a verdict names the showing it was given on. A verdict on a card shown before someone else corrected the output is refused, and the validator opens the card again#sk("a11"). Without this, the following happens under four eyes: Ana opens the card and sees 100; Bia corrects it to 999; Ana's still-open card approves; and 999 is released with an approval for an amount Ana never saw. It is a time-of-check to time-of-use race, in which "the resource's state can change between the check and the use"#sk("cwe367") — here the check is a person reading a screen, and the use is their click minutes later.

#fig(fig-stale(), caption: [The stale card. Bia's correction replaces the output that stands, so Ana's approval of the card she opened earlier would count toward an amount she never saw. Bound to its showing, it is refused; Ana opens the card again and approves 999, and since a correction counts as its author's approval, that is the second approval.])

Locking the occurrence while a card is open is the obvious alternative and the wrong one, because a card can stay open for hours. Binding the verdict to a recorded showing gives the same safety with no lock held while a person thinks.

== The Same Context the Model Had

The card shows what the model started from: references to immutable data, each with the exact *revision* that was read. The record keeps the reads the model actually received, not every read it attempted — in an agent loop a read can fail, be retried after the data moved, and succeed — so the person judges the case the model judged, and the card flags every input whose revision has changed since#sk("a9"). The same care applies at the wire: a verdict sent back as JSON is parsed strictly, refusing duplicate keys and keeping numbers exact, because RFC 8259 leaves duplicate names "unpredictable" and doubles round large amounts#sk("rfc8259", "a61"). A person's correction is the most authoritative value in the system and must not change on its way in.

#keyidea[Separation of duties is a property of the approvals that stand, not a count of verdicts; and a verdict is evidence only together with what its giver was shown.]

// ═════════════════════════════════════════════════════════════
= Releasing Once
// ═════════════════════════════════════════════════════════════

#opening[Everything so far decides whether an output may reach the world. The hardest promise is that it reaches it once. Decisions promises at most once. Within the database it holds that promise with several mechanisms that each cover what the others cannot, and the effect commits together with the record that says it happened; outside it, the promise leans on the outside world's own deduplication and an honest record of what is not yet known.]

== Exactly Once Is a Claim About a Boundary

The end-to-end argument explains why no lower layer can promise exactly-once effects. A network that suppresses duplicate messages cannot stop an application from originating its own retries, so "suppression must be accomplished by the application itself with knowledge of how to detect its own duplicates"#sk("e2e"). Helland drew the practical consequence: real systems use at-least-once messaging, and processing that is not naturally idempotent must remember "that the message has been processed so that subsequent attempts make no substantive change"#sk("life"). The guarantee therefore depends on where the effect lands. When it lands in the same database as the record, it can be made atomic with the decision. When it lands elsewhere, it can only be made idempotent.

== Within the Database

Gleam has no linear types, no way to make a value usable "exactly once", which Wadler described as values that "cannot be duplicated or destroyed"#sk("wadler"). So "once" is held by several mechanisms together#sk("a7"):

- *An opaque value.* The gated tool's executor accepts only a `Released` value, an opaque type#sk("opaque") that only the decision point constructs, inside the release. No other code path can hand the executor a bare refund. A separate *release check*, which compares the output with the world (does the balance cover this payout?), receives a different value that no executor accepts, so a check cannot keep the release and use it later#sk("readme").
- *A store constraint.* The occurrence's lock orders writers, and the store refuses a second `released` entry; in PostgreSQL a unique index enforces it even against a direct insert#sk("pg").
- *A savepoint.* The guard, the release check and the executor run inside a savepoint of the verdict's own transaction, so a tool that writes and then refuses leaves nothing behind#sk("readme", "pgsave").
- *A transaction type.* Actions accept only a transaction value the library's own helpers create, so "run the release outside a transaction" does not compile#sk("readme").

#fig(fig-release-tx(), caption: [The release, inside the verdict's transaction. The record is locked and loaded, the clock read, the showing and eligibility checked. The guard, the release check and the executor run in a savepoint; the verdict, the release and the notice that it settled are appended together, and all of it commits once.])

The executor's place inside the verdict's transaction is the one design choice whose rejected alternative is worth telling. In a prototype the executor ran after the verdict committed, and a crash between the two left a committed verdict, no release, and no way to give another verdict: the occurrence was stranded#sk("a1"). Inside one transaction, a crash before the commit leaves nothing, and a crash after it leaves everything.

The tool's own answer is typed. It can *refuse* (no, for good: with a person waiting, the verdict rolls back and the refusal is recorded afterwards in a transaction of its own; with nobody waiting, the occurrence ends refused), be *unsure* (a lost connection or timeout: nothing is recorded as refused, and the action is tried again), or report *contention* (nothing was written; send it again at once)#sk("readme"). Treating "I could not tell" as "no" would turn every network blip into a permanently refused payout.

#block(breakable: false)[#codefile("examples/usage/src/decisions_usage/clinic.gleam")[
```gleam
pub fn refund_fee() -> Gated(Refund, Tx) {
  Gated(
    name: "refund_fee",
    guard: fn(_tx, _subject) { Ok([]) },
    execute: fn(tx, released) {
      let refund: Refund = decisions.output(released)
      memory.put(tx, "refunded:" <> refund.fee,
        int.to_string(refund.cents))
      Ok(Nil)
    },
  )
}
```
]]

== Outside the Database

A refund at a payment provider cannot join the transaction. The gated tool therefore never calls the provider: it writes an instruction beside the release, in the same transaction, and a worker performs it afterwards under the *release key*. This is the transactional outbox, whose relay "might publish a message more than once"#sk("outbox"), made safe by an idempotency key the provider deduplicates on. Stripe's API is the familiar example — a retry with the same key returns the saved result — and an IETF draft standardises the `Idempotency-Key` header for the client whose request timed out and who cannot tell whether it succeeded#sk("stripe", "idemkey").

#fig(fig-outside(), caption: [An effect outside the database. The release and the instruction commit together; the worker calls the provider under the release key. When no answer comes, the record says the effect is uncertain, and a lookup by the same key settles it.])

The worker reports what happened: *performed* with a receipt, *not performed*, or *uncertain*. An uncertain effect is settled only by looking it up by its key, never by retrying blindly, because a blind retry "is how a payout happens twice"#sk("a7"). The record holds the uncertainty as a fact until evidence replaces it.

#keyidea[Inside the database, "once" is held by an opaque value, a unique constraint, a savepoint and a transaction type together. Outside it, "once" is a key the other system deduplicates by, and an uncertain outcome is looked up, never retried.]

// ═════════════════════════════════════════════════════════════
= Operating a Decision Point
// ═════════════════════════════════════════════════════════════

#opening[Triggers arrive twice, clocks disagree, job queues deliver late, the world moves on while a model is still thinking, and a decision is rarely the end of the story. This chapter covers the techniques that keep a decision point correct in production — idempotent admission, fencing, classified failures — then what follows a decision, how a decision point is deployed, and what its record teaches.]

== Admitting a Trigger Once

A message delivered twice must become one occurrence, so admission is keyed: the trigger's id, checked into a key every store can hold, is the occurrence's key, and a second admission finds the first and queues no second job. Each delivery of that job then says what it did — made the recommendation, ran another try, or found the key already recommended or ended — so an application emits its own event for a recommendation once#sk("a98", "a102"). The difficulty is the very first admission, when two transactions both look for a record that does not exist yet and both insert. That is the *phantom* problem, which databases solve with predicate locks that cover items "not currently in the database"#sk("critique"). Decisions requires every store to lock an id even before anything is stored under it; in PostgreSQL that is an advisory lock, whose meaning the application defines#sk("readme", "pglock").

Every action then reads the store's own clock after taking the lock, never the job queue's clock or a time taken earlier. PostgreSQL's `now()` returns the start of the transaction and does not move; `clock_timestamp()` "returns the actual current time"#sk("pgtime"). Reading after the lock keeps entries in time order, which is what makes the record's prefixes meaningful.

== Fencing Stale Work

A model can take a while, and a newer event about the same subject can arrive meanwhile: the customer sends a second message, the post is edited. A point declares the events that supersede it, and when one happens every record of that subject that has released nothing ends, held outputs included#sk("readme"). The hard case is work still in flight: a recommendation for the old message that commits after the new event finds nothing to supersede it.

Decisions closes that window by recording the expectation before the model runs. The transaction that receives a trigger first records the superseding event and then *expects* a recommendation under the trigger's key, under a lock per subject. A later event ends the expected record, and the late recommendation settles into an ended key and writes nothing — unless the key's own deadline had already passed, in which case it had lapsed and the late recommendation is kept, but expired#sk("a50", "a92"). The expectation also holds how many tries the model gets and when a recommendation is due, and it ends exactly one way: recommended, lapsed, superseded, abandoned by the application, or given up with the failure of its last try#sk("a92", "a100").

#fig(fig-supersede(), caption: [The superseding window. With no expectation before the model runs, the late recommendation for the older message commits after the newer event and is decided. With the expectation recorded first, the newer event ends it, and the late recommendation writes nothing.])

The idea is fencing. Chubby's *sequencers* let a server reject a request whose lock generation is no longer current#sk("chubby"); here the expectation on the record plays the generation, and the recommendation is checked against it under the lock. Checking "is this still the latest message?" inside the worker before writing would not do: that is another time-of-check to time-of-use race.

== Four Meanings of Failure

A job that delivers a wake-up or a notification can fail for unrelated reasons: the database was busy, the policy is not published yet, a record no longer decodes, or the occurrence simply moved on. Decisions classifies every refusal by what a runtime should do next: *redeliver* soon without counting (contention, where nothing was written), *back off* and count (it may pass later or never), *set aside* for an operator (only a person can fix it), or *drop* (the job is done)#sk("a39"). The classification is exhaustive over the refusal type, so a new kind of refusal cannot be retried by accident, and runtimes decide from it rather than from message text — the advice PostgreSQL gives for its own errors#sk("pgerr").

gRPC encodes the same distinctions for calls: `UNAVAILABLE` if the client can retry the call, `ABORTED` if it should retry at a higher level, `FAILED_PRECONDITION` if it should not retry until the system state is fixed#sk("grpc"). Setting aside is a message queue's dead-letter queue, which isolates messages that keep failing so someone can examine them#sk("sqs"). One distinction deserves emphasis because database clients often blur it. A deadlock or lock timeout means *nothing was written*, so running again is safe; a lost reply to a commit means the *outcome is unknown*, so the caller must read the record first#sk("a22").

== Notices and Followers

When a record settles, an expectation that ended before any recommendation included, the same transaction admits exactly one *settlement notice*. A job queue delivers it to the point's *follower*, which runs in the transaction that marks the notice delivered, so whatever it starts commits with the acknowledgement#sk("design", "pg"). Followers start from a notice delivered after the commit, under a key that makes a second start harmless, and never from inside the transaction that settles.

A model often proposes several commands at once: the steps of a deployment, or a reply and an invoice to issue. If each command were its own occurrence, one could be released while another still waits, and something would have to tell when the whole list is done. Decisions makes them a *bundle*: one occurrence whose output is the ordered list of named commands. One person judges the list in one verdict, with a reason for every item changed, removed or added; a correction asks the policy again on the final list; and one release hands that list to the gated tool#sk("a77").

#fig(fig-bundle(), caption: [Why a bundle is one occurrence. With an occurrence per command, one command is released while another still waits, and nothing says when the whole list is done. As one occurrence whose output is the list, the commands are judged in one verdict, the policy is asked again on a changed list, and the final list reaches the gated tool once.])

Job queues take the other shape, a batch of separate jobs: Sidekiq fires a `complete` callback "when all jobs in the batch have run once, successful or not"#sk("sidekiq").

== Agents: Hand Over, Then Start Fresh

Agent frameworks usually put human approval inside the run. LangGraph's `interrupt()` saves the graph state and waits; on resume "the runtime restarts the entire node from the beginning", so earlier side effects should be idempotent#sk("langgraph"). The OpenAI Agents SDK pauses a run on tools marked `needs_approval` and resumes it from saved state once each call is approved or rejected#sk("openai"). In both, the approval and the run are one thing, and a run parked for days resumes on days-old context.

The recipe used with Decisions keeps them apart. The agent's policy answers the gated call with a *handover*: the tool never runs and the run ends. The call becomes an occurrence; when it settles, the follower starts a fresh run from the world as it is, with the recorded outcome in its input#sk("a52", "a53"). A parked run that wakes on stale context was not hypothetical: with approvals that could expire, a test run told a customer a refund was done although none had run#sk("a17").

#fig(fig-handover(), caption: [An agent's gated call, handed over. The run ends before the tool runs; the call becomes an occurrence a person decides; its settlement starts a fresh run that sees the current world and the recorded outcome, and whose policy denies the gated call.])

== A Typical Deployment

#fig(fig-deploy(), caption: [A typical deployment. Every action runs as a verb inside the application's own transaction against one database, which holds the records, their heads, pending wake-ups, notices and outbox instructions. A job queue delivers wake-ups and notices at least once; an outbox worker carries instructions to providers under the release key.])

In production a decision point is an application component, not a service. The application owns its transactions, its database, its job queue, where policy versions are stored and who holds which decision set#sk("readme"). With PostgreSQL, the record, the application's own writes and the gated tool's writes commit together, and a durable job queue delivers wake-ups and notices; for workloads that accept losing everything on restart, the same desk can run on an in-memory store under a supervision tree#sk("readme").

Operating it means watching a few things. Queues per decision set show where people are the bottleneck. Items *set aside* are the operator's inbox: records that no longer decode, policies that cannot be published, deliveries that keep failing; a trigger's job set aside abandons its key, so the record says why it ended#sk("a101"). Every pending wake-up and notice must have a job, so a sweep at start re-admits any that lost theirs#sk("readme"). And uncertain effects are a standing list to reconcile against the provider by release key.

== Learning from the Record

The record also answers the question behind the autonomy ladder: how often would people have agreed with the model? An occurrence is *judged* when people let an output through — an approval lets through the output that stands, a correction its own output, a rejection nothing — and it counts once: it *agrees* when the output let through equals the recommendation#sk("a24", "a14"). Counting each verdict would inflate agreement exactly where the policy demanded more scrutiny. Outputs released with no person are not judged, which is why sampling matters at the higher rungs. Each occurrence also exports as a self-contained example, so a candidate model or policy can be replayed over past decisions with no network and no effects#sk("readme").


// ═════════════════════════════════════════════════════════════
= The Ideas Together
// ═════════════════════════════════════════════════════════════

#opening[Decisions is a small number of ideas applied without exception. Each has a long history; what the library adds is their composition at one place in a system, with every guarantee tied to a mechanism.]

== What Holds What

- *Who decides* is separated from *who proposes*, and from *who acts*: Clark–Wilson's separation of duty, applied to models.
- *What happened* is a ledger folded into a status; every derived view decides nothing.
- *Whether a person is needed* is versioned data that halts on what it cannot know and asks a person: fail-safe defaults, as in XACML.
- *Who may decide* is computed from the approvals that stand, per alternative, with the sets their givers held.
- *What a verdict means* is bound to what its giver was shown.
- *Once* is held by an opaque value, a constraint, a savepoint and a transaction type in the database, and by an idempotency key and a lookup outside it.
- *Time* is a comparison against the record under a lock; a job only prompts it.
- *Staleness* is fenced by recording an expectation before the work begins.
- *Failure* is classified by what should happen next.

Two ideas are the library's own contribution. The first is treating the autonomy ladder as data: one decision point moves between asking everyone, sampling, an undo window and full autonomy by publishing a policy, and the policy is safe when its inputs are missing. The second is putting the release inside the lifecycle: the effect happens in the transaction that accepts it, guarded so that the type system, the database and the transaction each refuse a second release.

The library is also explicit about what it does not do: it calls no model provider, runs no agent loop, performs no effect outside the application's database, and delivers no jobs itself#sk("readme"). Some ideas are planned rather than built, among them *blind review*, in which a person judges without seeing the model's answer so that it cannot anchor them#sk("readme", "a15") — the same concern as the automation bias that the AI Act asks overseers to stay aware of#sk("aiact").

#pullquote[A model may propose anything. The world sees only what was decided, by whom it was decided, and once.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Specifications, papers and documentation for the concepts and comparable systems come first; the library's own README, design layer, decision records and source, at the `main` branch of `gleam-dream/decisions`, follow. Bracketed numbers in the text point to them.
]

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 8.6pt)
  for (i, (key, title, source, url)) in works.enumerate() {
    block(above: 0.72em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 6.2pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5.4pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
