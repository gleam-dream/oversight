#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Replaying the Program: Model Recording, Capture Safety and Historical Builds with Retrace",
  short-title: "Replaying the Program")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 24mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Lustre · Model-View-Update", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Replaying\ the Program]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Model recording, capture safety and\ historical builds with Retrace]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Messages · Checkpoints · Inert frames · Builds · Erasure", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on session replay", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Replaying the Program]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Why a recorded message stream can rebuild\ an application, and what it takes to do so safely]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam, typeset with Rust syntax highlighting. They match Retrace 0.2.0 and `retrace_frontend` 0.3.0.])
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
= Session Replay and What It Records
// ═════════════════════════════════════════════════════════════

#opening[A bug report that says "the reservation button stopped working" carries almost none of what a developer needs. The person who filed it saw the clicks, server replies and screens that led there; the developer sees a sentence. Session replay closes that gap by recording enough of a running program to show it again later. What it records decides everything else: what a replay can explain, what it can leak, and what it costs to keep.]

== Three Layers

Evan Czaplicki opened the announcement of Elm's 0.18 debugger with this complaint: the person who opened the report "already had all this information", and ideally the developer "could just replay their exact session".#src(2) There are three layers a recorder can capture.

*Pixels* are a video of the screen. They need nothing from the application and capture everything visible, private or not.

The *document* is the page's DOM. Recorders in the rrweb family serialize a full snapshot and then record every change scripts make to it, observed through `MutationObserver`, along with mouse, scroll and input events.#src(13) The player rebuilds the document in an iframe and runs none of the page's scripts.#src(13, 14) This is the layer most commercial session-replay products record, and its privacy controls are masking and blocking rules applied to the DOM.#src(14, 16)

The *program* is the application's model at a starting point plus the messages it accepted afterwards. Replay feeds the messages through the same update function and renders the result with the same view. The recording holds what the program believed rather than what the screen showed, and it is available only to programs written in a particular way, which the next chapter describes.

#fig(fig-three-recordings(), caption: [Three things a session recording can hold. Each layer needs a different player and sees a different amount of the user's data by default. Retrace records the third.])

== Where Replay Is Used

Replay serves three audiences. Developers use it to reproduce a defect from a real session instead of a description; Elm's 0.18 announcement described a QA engineer exporting a session and a developer importing it to see the bad server data directly.#src(2) Support teams use it to see what a customer saw. Product teams use document recorders for analytics, which is the use that put session replay in front of privacy researchers (Chapter 3).#src(15)

A deployed system has the same shape whatever it records. A recorder in the page writes to a local queue; the queue uploads batches to an ingestion endpoint; the host stores them, first in a database and later in cheaper object storage; and a viewer reads them back into a player. Each stage has its own failure modes, and Chapters 5 and 6 return to them.

#fig(fig-session-path(), caption: [A session replay deployment. The device records and queues; the host admits, stores and archives; inspection reads a verified range later and drives a player built from the code that recorded it.])

== Where Retrace Sits

Retrace records explicitly selected application state and messages, delivers them durably and reconstructs a session for inspection.#src(34) It records the program layer, for Gleam applications built with Lustre. A portable core owns recording and reconstruction, a frontend package owns capture, delivery and the replay player, and a server package owns admission, storage and retrieval on the BEAM; the packages are experimental.#src(34, 35) It states two boundaries plainly: it does not record pixels, arbitrary DOM changes or native screens, and it is a library for a host to run, not a hosted service, so authentication, tenancy, consent and retention remain the host's decisions.#src(35)

Its contribution is not the idea of model replay, which is more than a decade old, but three answers to questions a production replay system cannot avoid: how to keep private data out of a replay without changing what the replay shows (Chapter 3), which code a recording may be replayed with (Chapter 4), and when a deleted session is really gone (Chapter 6).

// ═════════════════════════════════════════════════════════════
= Model-View-Update and the Replayable Program
// ═════════════════════════════════════════════════════════════

#opening[Model replay rests on a property most user-interface code lacks: the whole state of the program is one value, and the only way to change it is a function of the old value and a message. The Elm Architecture made that property the default for a whole ecosystem. This chapter explains the architecture, why it turns replay into a fold, and how it reached Redux and Gleam.]

== The Architecture

The Elm guide describes three parts: the *model*, the state of the application; the *view*, which turns that state into HTML; and *update*, which changes the state in response to messages. The guide says the pattern "seems to emerge naturally" from Elm programs rather than being designed first.#src(1) Lustre, the Gleam framework Retrace targets, follows the same Model-View-Update architecture and credits Elm for it.#src(6)

What makes replay possible is where effects live. Lustre's `Effect` type "treats side effects as data": `update` returns a description of the work, and the runtime performs it and sends any result back as a message.#src(7) A click, an HTTP reply, a timer tick and a native call's result therefore all reach `update` the same way.

#fig(fig-mvu(), caption: [The Model-View-Update loop. `update` and `view` are pure; the runtime performs the effects `update` describes and returns their results as messages. Every input the program sees crosses one boundary, in one form.])

== Replay as a Fold

If every input is a message and `update` is pure, the model at any moment is a function of the initial model and the messages accepted so far. Replaying a session is folding the recorded messages through `update`. Elm Reactor's 2014 announcement put it this way: the program's state is "determined entirely by the recorded input events", so the debugger reaches any point by replaying the events before it.#src(3)

The same announcement introduced *snapshots*: Elm Reactor saved the model every 100 events, so reaching any point replayed at most 100.#src(3) Event-sourced systems do the same; Akka Persistence restores the latest snapshot and replays only later events.#src(11) Retrace calls its snapshots *checkpoints*. A model snapshot can do one thing a DOM snapshot cannot: because the player computes the same state independently, it can *check* the snapshot. Retrace compares each checkpoint it meets with the state it has computed, using the application's equality, and refuses the range if they differ, which turns a nondeterministic reducer into a visible error instead of a wrong picture.#src(37)

#fig(fig-fold(), caption: [State as a fold. Replay from the start decodes m0 and reduces every message; replay from a checkpoint decodes a saved model and reduces only the rest. A deterministic reducer reaches the same m5 either way.])

In Retrace's portable core the fold is three calls: start a recording, record messages, replay them with the reducer.

#codefile("record one message and replay it")[
```rust
let origin = retrace.Origin("git-consumer", "counter-v1")
let assert Ok(#(recorder, checkpoint)) = retrace.start(origin, 0)
let assert Ok(#(_, entry)) =
  retrace.record(recorder, 3, elapsed_ms: 20)
let assert Ok(player) =
  retrace.replay(checkpoint, "counter-v1", fn(state, message) {
    Ok(state + message)
  })
let assert Ok(player) = retrace.step(player, entry)
assert retrace.model(player) == 3
```
]

The player accepts only the next entry in sequence, from the same recording and contract, with time that does not go backwards; anything else, including a reducer error, returns a typed failure and leaves the previous player usable.#src(36, 45)

== From Elm to Redux

Elm's time-travelling debugger began with Laszlo Pandy's work in 2013.#src(2) Elm Reactor (2014) let a developer pause, step backwards and forwards, and even replay recorded inputs through edited code.#src(3) Elm 0.18 (2016) narrowed the goal to importing and exporting the exact event sequence, "from mouse clicks to HTTP requests".#src(2)

Redux carried the idea to JavaScript. Its documentation says it took cues from Elm, that Elm's updaters play the role of reducers, and that it was written while preparing a talk called "Hot Reloading with Time Travel".#src(4) It also names the price: time travel and "record and replay" work only because reducers are pure, and its style guide forbids reducers from calling `Date.now()`, generating random values or doing asynchronous work, because time-travel debugging calls reducers many times with old actions.#src(4, 5) JavaScript cannot enforce that rule; Elm and Gleam make it the easy path. Retrace's recording work was informed by Time Travel, a development-only Lustre debugger that records messages and model snapshots.#src(33)

A debugger and a session recorder share the fold and little else. A debugger keeps history in the developer's own page. A recorder runs on a stranger's device, ships history over a network for long storage, and replays it elsewhere, often after several deploys. Those differences raise the questions in the rest of this booklet.

// ═════════════════════════════════════════════════════════════
= Determinism, Effects and Capture Safety
// ═════════════════════════════════════════════════════════════

#opening[A fold reproduces a session only if the log holds every input that mattered and the replay repeats none of the program's effects. A recording that leaves the user's device must also hold nothing it should not. These three requirements pull against each other, and this chapter shows where. Its second half explains Retrace's most original idea: recording decisions instead of inputs when an input cannot be recorded.]

== Record the Nondeterminism

Martin Fowler's 2005 description of event sourcing stores every change as an event so that state can be rebuilt by replay, and names two hazards. Replaying an event that sent a message to an external system sends it again, so the external system must sit behind a *gateway* disabled during replay. Replaying an event that queried an external system gets today's answer, so the gateway must remember the original responses.#src(8) The record-and-replay debugger rr reaches the same rule at machine level: it records the inputs a process receives from the kernel plus a few nondeterministic CPU effects, and recomputes everything else, so a failure recorded once can be debugged "deterministically, as many times as you want".#src(9, 10)

Model-View-Update needs no gateways because the runtime is the only one. An HTTP reply is a message `update` received, so recording the message records the reply. Retrace states the rule for applications: record effect results as ordinary messages, record time and randomness that affect state inside events, and omit only transitions that cannot affect the model.#src(36)

#fig(fig-nondeterminism(), caption: [The determinism boundary. Live, inputs arrive from the world and an interpreter performs effects; every message the reducer saw is recorded. In replay the same messages come from the log and no interpreter exists.])

== Replay Without Effects

An *inert* replay runs the reducer and the view but nothing the runtime would normally do. Retrace's player mounts the recording's own build in a frame whose only inputs are "load this range" and "seek to this time". It validates the whole range before showing anything, renders the application's own view inside an element marked with the HTML `inert` attribute, which removes it from focus and click handling, and discards every message the view produces.#src(37, 20) The historical entrypoint imports codecs, reducer and view, never the live HTTP client or native bindings.#src(37)

For hosted viewers that serve many applications' code, browser isolation adds a second layer. The frame is sandboxed with scripts allowed but no shared origin, so it cannot reach the viewer's storage or cookies; a content security policy blocks network access; and every message across the boundary is checked for the exact sender window, origin, protocol version and a per-load nonce, as MDN advises for `postMessage`.#src(21, 22, 37) The design is candid that none of this proves a reducer pure: function types and an inert DOM do not stop an effect hidden in application code, so the guarantee is a discipline enforced by convention.#src(37)

#fig(fig-frame(), caption: [An inert replay. The viewer sends a range and a seek; the sandboxed frame reduces recorded messages into validated snapshots and renders one through the application's own view, discarding its messages. The browser blocks network access and checks every message.])

== How Document Recorders Leak

In 2017 Englehardt, Acar and Narayanan found session-replay scripts from seven providers on 482 of the 50,000 most popular sites, and documented credit-card details, medical conditions and prescriptions reaching providers despite their masking. They called manual redaction of displayed data "a fundamentally insecure model" and argued for masking all inputs by default.#src(15) Products have moved that way: Sentry's Session Replay masks all text and inputs and blocks media by default, in the browser, before anything is sent.#src(16) The structure is unchanged, though: the recorder sees the whole page and subtracts what the rules name.

The GDPR frames the duty the other way round: personal data must be "limited to what is necessary", and by default only data "necessary for each specific purpose" may be processed.#src(17, 18) A model recorder can meet it directly. Retrace leaves the decision with the application, which projects a safe model and safe messages before anything is encoded; it does not attempt automatic redaction, because "debugger formatters cannot redact data already captured", and a viewer-side filter cannot establish privacy.#src(36, 34)

#fig(fig-redaction-where(), caption: [Where private data stops. A document recorder receives every text node and relies on rules to remove private ones; a miss travels to the player. A model recorder receives only the application's projection, so an unprojected value never exists downstream.])

== The Placeholder Problem

The obvious way to make a model safe is to replace each private string with a placeholder and keep the reducer. Retrace's design shows why that fails for any program that validates what users type.#src(37, 42)

Take a form whose private label must have at least three characters. The user types `x`; live, validation fails and the screen shows an error. Replay the session with the label replaced by *Protected content* and the same validator sees sixteen characters and passes. The replay shows a valid form, perhaps the next step of a workflow, that never happened.#src(42) Once a recording omits an input, a reducer that reads that input is no longer deterministic over the recording.

#fig(fig-placeholder(), caption: [The placeholder problem. Live, the validator rejects `x`. Replaying with a placeholder reruns validation on text the user never typed. Replaying a recorded observation adopts the original decision and checks only its consistency.])

== Recording Decisions Instead

Retrace's answer is a second replay strategy, *protected observations*. Instead of the inputs that led to a decision, the recording holds the decision: that a field had content (not what it was), the validation result, loading and outcome states, and presentation choices the view needs. Replay does not rerun business logic; it adopts each observation as the next state after checking that the observation is internally consistent. Both strategies feed the same view the live application uses, and neither runs live effects.#src(34, 37)

In the basic example the observation type reuses the screen's state with a field type that cannot hold text, and the replay "reducer" only checks:#src(43)

#codefile("protected example: replay adopts the recorded decision")[
```rust
pub type Presence {
  Absent
  Present
}

pub type Observation =
  screen.State(Presence)

pub fn adopt(
  _before: Observation,
  after: Observation,
) -> Result(Observation, String) {
  check(after)
}
```
]

Because one view is parametric in its field type, it renders a live text label and a recorded presence through a display function each entrypoint supplies.#src(42) The limits are stated: excluded text, its geometry, unrecorded decisions and external state cannot be reconstructed.#src(37) An observation shows what the program decided, not what the user saw in a field whose content was never kept.

#pullquote[Replacing a private input does not hide it from the reducer. It gives the reducer a different input.]

#keyidea(title: "Retrace's first idea")[Redaction changes a program's inputs, and therefore its decisions. Where deterministic replay over safe inputs is impossible, record the decisions themselves and replay by adoption, through the same view the live application uses.]

// ═════════════════════════════════════════════════════════════
= Which Code Replays a Recording
// ═════════════════════════════════════════════════════════════

#opening[A recording of messages means nothing without the reducer that interprets them and the view that renders the result, and both change with every deploy. A session recorded on Monday may be inspected on Friday, after its build has vanished from everywhere except a user's cached tab. Different ecosystems answer "which code?" differently; Retrace's answer is its second idea.]

== Old Events, New Code

Sometimes replaying old inputs through new code is the point. Elm Reactor advertised it for fixing a bug while keeping the session that exposed it.#src(3) Long-lived event stores must do it, because their events outlive every version of the code: Akka Persistence's guide starts from the fact that events are usually never deleted and offers adapters that promote old events to the current schema during recovery.#src(12) Fowler notes that when business rules themselves change over time, replaying old events faithfully can require bi-temporal modelling, which he advises avoiding unless necessary.#src(8)

Elm 0.18 took the other side for exported sessions: when a history no longer matches the program, because messages were renamed or removed, the debugger detects it at compile time and explains why, rather than failing with a runtime exception "created by your debugging tools".#src(2)

== One Recording, One Build

For inspection, an upgraded reducer is not a better replay but a different program. Retrace's rule is that a recording replays only against its own build: a missing or incompatible build refuses playback with an explanation, and the viewer never substitutes the current one.#src(37) The compiled replay entrypoint, its styles and assets become a retained *replay artifact*, kept as long as any recording needs it, including after a rollback.#src(37)

The same problem appears in ordinary deployments as *version skew*: client and server running different versions. Vercel's remedy, version locking, routes an old page's requests to the deployment that served it.#src(32) Retrace applies version locking to time instead of requests. Because the application carries its build identity offline, a cached page or an older mobile installation keeps recording under its original identity, and an update starts a new session under the new one.#src(37, 39)

#fig(fig-skew(), caption: [Version skew across a deploy. A tab opened before the deploy keeps running and recording the old build. Later, the viewer replays each session with its own build, and refuses one whose build is gone rather than render it with today's code.])

== Naming a Build

What identifies "the build"? Not a release number, and not a commit. The Reproducible Builds project defines a reproducible build as one where the same source, environment and instructions yield bit-identical output, and counts environment variables, dependency versions and configuration among the inputs.#src(30) Two builds of one commit with different inputs are different programs. Retrace therefore keeps three values apart: the *source revision*, which is provenance; the *build identity*, allocated once per live-and-replay pairing before bundling and injected into both; and the *artifact digest*, computed after bundling and stored outside the bundle, since a bundle cannot contain its own final hash.#src(39)

#fig(fig-identities(), caption: [Three identities. One revision can produce several builds; each build gets one identity before bundling, shared by its live bundle and its replay artifact; each artifact's digest is computed afterwards and recorded in a manifest outside the bundle.])

Error-tracking tools reached a similar structure. Sentry first matched source maps to scripts by filename, which broke whenever serving paths changed, and now injects a unique debug ID into each built file and its map.#src(31) A build identity does the same job for a replay artifact. The resulting release order is: build, exercise a recording against the artifact, store the immutable bytes under the identity, verify retrieval, and only then release the application.#src(37) Retrace ships the identity rule and the refusal; artifact signing and a registry are left to the deployment.#src(35)

#keyidea(title: "Retrace's second idea")[The replay artifact is part of the recording. A session is meaningful only with the exact build that produced it, so the build identity travels with the session and playback refuses any other build.]

// ═════════════════════════════════════════════════════════════
= Delivery and Storage in Production
// ═════════════════════════════════════════════════════════════

#opening[A recording that exists only in a browser tab is lost when the tab closes, and a recording on a server must survive the server's own failures. Moving data between systems that can each fail at any moment is an old problem with well-known patterns. This chapter shows how they fit a page that can vanish without warning.]

== Batches and Checkpoints

Uploading every message separately costs a request each; uploading a whole session at the end loses it if the page dies. Recorders batch. In Retrace a batch is one checkpoint followed by up to 128 consecutive messages, and it is at once the unit of upload, of deduplication on the server and of replay paging.#src(36) The application chooses a flush window: a batch opens at an observation, closes when the window after it ends (or earlier, when full), and carries the model before its first message as its checkpoint, so the model is encoded once per batch.#src(36) The trade-off is visible in the timeline: a replay range can begin only at a checkpoint, so a longer window means fewer uploads and coarser seeking.

#fig(fig-batches(), caption: [Batches on a one-second flush window. Each batch opens at an observation and carries the model before it as its checkpoint. Replay ranges start only at checkpoints.])

== The Outbox in the Browser

The transactional outbox pattern lets a service publish a message without a distributed transaction: it stores the message locally and a relay forwards it later. Because the relay can publish twice, receivers must be *idempotent*, able to receive the same message more than once safely.#src(25, 26) Retrace's client is an outbox. A batch is saved in IndexedDB or a native store before upload, retried after failure or restart, and removed only when the server's acknowledgement names its session and last sequence.#src(36) The server is the idempotent receiver: an acknowledgement means the database committed the batch, an exact retry returns the same acknowledgement, and different content for an accepted range is a conflict.#src(35, 38) Each server-opened session comes with a write token that every upload must present, so only the session's writer can append to it.#src(41)

The guarantee has an edge worth knowing. Saving locally is asynchronous, so a page that dies before the save completes loses that transition, and storage eviction, background suspension on mobile and power loss are outside the guarantee.#src(36)

== Retries, Jitter and the Leaving Page

Failures that a repeat cannot fix, such as an erased session or a conflicting batch, end delivery for that session; everything else waits and retries.#src(36) The AWS Well-Architected guidance gives the reasoning for how to wait: immediate retries at scale make a retry storm, exponential backoff lowers the rate, and because clients that failed together back off together, *jitter* must randomize the intervals and a cap must bound them.#src(27) Retrace doubles its wait from 1.5 seconds to a 60-second cap and draws each wait from the upper half of the step.#src(36)

#fig(chart-backoff(), caption: [A jittered retry schedule. After the nth consecutive failure the step doubles up to a cap; the actual wait is drawn from the darker band, so clients that failed together do not retry together.])

Pages end abruptly. Chrome's Page Lifecycle guidance treats the transition to hidden as the last state a page reliably observes and the place to send unsent data, and calls `unload` extremely unreliable on mobile.#src(24) The Fetch standard's `keepalive` flag lets a request outlive its page, within 64 KiB of bodies in flight.#src(23) When a page is hidden, Retrace closes the open batch and hands unacknowledged batches to a keepalive send, oldest first and within that budget. The hand-over is an extra attempt; batches stay queued until acknowledged, and duplicates are harmless because the server is idempotent.#src(36)

== Archival

Object storage is cheaper than a database, but an upload and a database commit cannot be one transaction. Retrace acknowledges once the database commits and archives later, after a session goes idle, grouping whole batches into objects of up to 1000 entries.#src(38) Its archival follows a plan-then-publish algorithm: record the object's key, digest and full contents in the database; upload; read the object back and compare it with the plan; only then switch readers to the object and drop the database copy. A failure at any step leaves the database copy readable and the plan available to a replacement worker.#src(38) Object keys are immutable, which matters because Amazon S3 resolves concurrent writes to one key by last writer wins and offers no locking: two workers that upload the same planned bytes write the same object.#src(28) Reads verify every object's digest and fail a page as a whole rather than return part of a range.#src(38)

#keyidea[The client is an outbox and the server an idempotent receiver. An acknowledgement means commit, archival never reduces the committed copy, and every read verifies what it returns.]

// ═════════════════════════════════════════════════════════════
= Erasure and the Late Write
// ═════════════════════════════════════════════════════════════

#opening[A store of session recordings will be asked to delete one. The GDPR gives people the right to erasure "without undue delay".#src(19) Deleting rows and objects is easy. Knowing that deletion is finished is not, because an upload started before the deletion may land after it. Retrace's third idea is to refuse to report completion until that is ruled out.]

== The Late Write

An archive worker decides to upload an object and stalls: a garbage-collection pause, a suspended virtual machine, a slow network. Erasure deletes every object it can find and reports success. The worker resumes and its upload, which the object store has no reason to refuse, publishes the object again. The session was reported erased and is not.

The tempting fix is a timeout. Retrace's design rejects every such inference: time since the upload was scheduled bounds nothing, because a worker can pause and send its request arbitrarily later; and a timeout, an expired lease, a dead worker, an absent object, a successful DELETE or a cancellation flag each leaves open that a request already issued can still land.#src(40, 38)

#fig(fig-late-put(), caption: [The late write. Above, erasure infers from a timeout that a paused upload is dead and reports success; the upload lands afterwards. Below, the upload was recorded before dispatch, so erasure reports one unresolved writer and keeps the key until it is resolved.])

== Fences, Attempts and Quiescence

Retrace's erasure has three parts. A *fence* atomically stops admission, archival, search and reads for the session and records every object key it has; a retained *tombstone* lets later passes delete objects that appear afterwards without making the session readable.#src(38) Every upload is recorded as a *write attempt* before it is dispatched, so the facts survive any crash: in flight, failed, completed, or proven quiescent.#src(40) And whether an unresolved attempt can still publish, its *quiescence*, is decided by the host, which alone knows its credential lifetimes and its provider's guarantees. On every pass Retrace asks a host function about each unresolved attempt; the local-directory adapter shows the narrowest honest answer:#src(40, 44)

#codefile("a host's answer: can this upload still publish?")[
```rust
pub fn quiesced(
  attempt: retrace_server.WriteAttempt,
) -> retrace_server.Quiescence {
  case attempt.state {
    retrace_server.Failed ->
      retrace_server.Quiescent(
        "the local adapter finishes every write before put returns",
      )
    _ -> retrace_server.MayPublish
  }
}
```
]

A put that returned an error has finished inside the calling process, so it cannot land later; a put that never returned is left unresolved. Erasure reports "erasing", "awaiting writers" with a count, or "erased", and only the last is final. The design accepts that erasure may stay incomplete indefinitely when the host cannot prove quiescence, and calls that the intended state.#src(40)

== Beyond the Library

Completed erasure covers what Retrace manages, not provider versions or backups.#src(38) In an S3 bucket with versioning, a simple DELETE inserts a delete marker and keeps every earlier version until each is deleted by its version ID.#src(29) A host must also reapply tombstones after restoring a backup.#src(38)

#keyidea(title: "Retrace's third idea")[Never infer that an upload has stopped. Record every attempt before dispatch, ask the host for a stated basis for each unresolved one, and make "not yet erased" a typed, honest answer.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Coda: Questions to Ask of Any Replay System]
// ═════════════════════════════════════════════════════════════

#opening[The concepts here are old individually. The Elm Architecture made programs folds over messages; event sourcing and rr taught that only nondeterminism needs recording and that effects stay out of replay; outboxes, idempotent receivers and jittered backoff are the standard vocabulary of delivery. Retrace adds three refusals at the seams: it will not redact by changing a program's inputs, will not replay a session with another build, and will not call a session erased while an upload might land.]

Each refusal moves a decision to whoever holds the facts. The application owns what is safe to record and whether its reducer is pure. The build pipeline owns build identity and artifact retention. The host owns authentication, consent, retention and the proof that an upload has stopped.#src(35, 37, 38)

The same questions apply to session replay in any ecosystem. What layer does it record, and what does that layer see by default? Where are private values removed, and could removal change what the replay shows? What stops the replay from repeating effects? Which code interprets an old recording? What does an acknowledgement promise, and what does "deleted" promise?

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–33 are specifications, papers, documentation and engineering writing from outside Retrace. Entries 34–45 are Retrace's own README, design layer, decision records and examples. Bracketed numbers in the text, such as #src(37), point to them.
]

#let works = (
  ("The Elm Architecture", "An Introduction to Elm", "https://guide.elm-lang.org/architecture/"),
  ("The Perfect Bug Report: Debugging with Elm 0.18", "Evan Czaplicki, elm-lang.org, 2016", "https://elm-lang.org/news/the-perfect-bug-report"),
  ("Time Travel made Easy: Introducing Elm Reactor", "Michael James, elm-lang.org, 2014", "https://elm-lang.org/news/time-travel-made-easy"),
  ("Prior Art", "Redux documentation", "https://redux.js.org/understanding/history-and-design/prior-art"),
  ("Redux Style Guide", "Redux documentation", "https://redux.js.org/style-guide/"),
  ("lustre", "HexDocs (Lustre v5)", "https://hexdocs.pm/lustre/lustre.html"),
  ("lustre/effect", "HexDocs (Lustre v5)", "https://hexdocs.pm/lustre/lustre/effect.html"),
  ("Event Sourcing", "Martin Fowler, 2005", "https://martinfowler.com/eaaDev/EventSourcing.html"),
  ("rr: lightweight recording and deterministic debugging", "rr project", "https://rr-project.org/"),
  ("Engineering Record and Replay for Deployability", "O'Callahan et al., USENIX ATC 2017", "https://www.usenix.org/conference/atc17/technical-sessions/presentation/ocallahan"),
  ("Snapshotting", "Akka Persistence documentation", "https://doc.akka.io/libraries/akka-core/current/typed/persistence-snapshot.html"),
  ("Schema Evolution for Event Sourced Actors", "Akka Persistence documentation", "https://doc.akka.io/libraries/akka-core/current/persistence-schema-evolution.html"),
  ("rrweb observer", "rrweb-io/rrweb on GitHub", "https://github.com/rrweb-io/rrweb/blob/master/docs/observer.md"),
  ("rrweb guide: options and privacy", "rrweb-io/rrweb on GitHub", "https://github.com/rrweb-io/rrweb/blob/master/guide.md"),
  ("No boundaries: Exfiltration of personal data by session-replay scripts", "Englehardt, Acar, Narayanan, Princeton CITP, 2017", "https://blog.citp.princeton.edu/2017/11/15/no-boundaries-exfiltration-of-personal-data-by-session-replay-scripts/"),
  ("Session Replay: Protecting user privacy", "Sentry documentation", "https://docs.sentry.io/platforms/javascript/session-replay/privacy/"),
  ("GDPR Article 5: Principles relating to processing of personal data", "Regulation (EU) 2016/679", "https://gdpr-info.eu/art-5-gdpr/"),
  ("GDPR Article 25: Data protection by design and by default", "Regulation (EU) 2016/679", "https://gdpr-info.eu/art-25-gdpr/"),
  ("GDPR Article 17: Right to erasure", "Regulation (EU) 2016/679", "https://gdpr-info.eu/art-17-gdpr/"),
  ("inert", "MDN Web Docs", "https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Global_attributes/inert"),
  ("<iframe>: sandbox", "MDN Web Docs", "https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/iframe"),
  ("Window.postMessage(): Security concerns", "MDN Web Docs", "https://developer.mozilla.org/en-US/docs/Web/API/Window/postMessage"),
  ("Fetch Standard: keepalive", "WHATWG", "https://fetch.spec.whatwg.org/"),
  ("Page Lifecycle API", "Chrome for Developers", "https://developer.chrome.com/docs/web-platform/page-lifecycle-api"),
  ("Pattern: Transactional outbox", "microservices.io", "https://microservices.io/patterns/data/transactional-outbox.html"),
  ("Idempotent Receiver", "Enterprise Integration Patterns", "https://www.enterpriseintegrationpatterns.com/patterns/messaging/IdempotentReceiver.html"),
  ("REL05-BP03 Control and limit retry calls", "AWS Well-Architected Framework", "https://docs.aws.amazon.com/wellarchitected/2022-03-31/framework/rel_mitigate_interaction_failure_limit_retries.html"),
  ("Amazon S3 data consistency model", "Amazon S3 User Guide", "https://docs.aws.amazon.com/AmazonS3/latest/userguide/Welcome.html#ConsistencyModel"),
  ("Deleting object versions from a versioning-enabled bucket", "Amazon S3 User Guide", "https://docs.aws.amazon.com/AmazonS3/latest/userguide/DeletingObjectVersions.html"),
  ("Definitions: reproducible builds", "Reproducible Builds", "https://reproducible-builds.org/docs/definition/"),
  ("Debug IDs", "Sentry documentation", "https://docs.sentry.io/platforms/javascript/sourcemaps/troubleshooting_js/debug-ids/"),
  ("Skew Protection", "Vercel documentation", "https://vercel.com/docs/skew-protection"),
  ("timetravel", "bmehder/timetravel on GitHub", "https://github.com/bmehder/timetravel"),
  ("Retrace README", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/README.md"),
  ("Retrace design: foundation and system", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/docs/design/design.typ"),
  ("Retrace design: recording", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/docs/design/recording/design.typ"),
  ("Retrace design: replay", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/docs/design/replay/design.typ"),
  ("Retrace design: archive", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/docs/design/archive/design.typ"),
  ("Keep build, artifact and source identities separate", "Retrace decision record", "https://github.com/gleam-dream/retrace/blob/main/docs/adr/0010-keep-build-artifact-and-source-identities-separate.md"),
  ("Complete erasure only after every admitted upload is quiescent", "Retrace decision record", "https://github.com/gleam-dream/retrace/blob/main/docs/adr/0019-complete-erasure-only-after-uploads-quiesce.md"),
  ("Issue session identity and a write token on the server", "Retrace decision record", "https://github.com/gleam-dream/retrace/blob/main/docs/adr/0022-issue-session-identity-and-a-write-token-on-the-server.md"),
  ("Basic example: protected observation replay", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/examples/basic/README.md"),
  ("Protected example: observation schema (source)", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/examples/basic/src/protected_example/observation.gleam"),
  ("retrace_server/directory (source)", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/packages/retrace_server/src/retrace_server/directory.gleam"),
  ("Core-only usage example (source)", "gleam-dream/retrace on GitHub", "https://github.com/gleam-dream/retrace/blob/main/examples/basic/src/usage_core.gleam"),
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
