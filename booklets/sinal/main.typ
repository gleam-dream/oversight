#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Observing Without Interfering: Telemetry on the BEAM and the Design of Sinal",
  short-title: "Observing Without Interfering")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 18mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · telemetry", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 146mm, block(width: 124mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 40pt, fill: paper)[Observing\ Without Interfering]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Telemetry on the BEAM\ and the design of Sinal]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Events · Handlers · Spans · Correlation · Forwarding · Ownership", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on observation", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Observing Without Interfering]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      What telemetry is, what it costs, and how a\ typed library keeps it from harming the work it watches]
    #v(10mm)
    #box(width: 30mm, emblem())
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam against Sinal 0.3.0, typeset with Rust syntax highlighting.])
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
= Events, Not Formats
// ═════════════════════════════════════════════════════════════

#opening[Every running system leaves evidence of what it is doing: a request finished, a query took forty milliseconds, a job was retried. Telemetry is the practice of reporting that evidence in a form other code can consume, and observability is what an operator gains when the evidence answers questions nobody anticipated. This chapter separates the words that are often used interchangeably (events, logs, metrics, traces) and fixes the vocabulary the rest of the booklet uses.]

== Telemetry and Its Signals

OpenTelemetry defines telemetry as "data emitted from a system and its behavior", and observability as what "lets you understand a system from the outside".#src(3) Three kinds of telemetry dominate practice. A *log* is "a timestamped message emitted by services or other components", kept whole and read later. A *metric* is an aggregation "over a period of time of numeric data": a count, a sum, a histogram. The occurrences that fed it are gone, which is what makes metrics cheap to keep for months. A *trace* "records the path taken by a single request" as a tree of *spans*, each representing "a single unit of work or operation".#src(3) The OpenTelemetry specification calls a trace "a directed acyclic graph (DAG) of Spans".#src(4)

Underneath all three sits something simpler: the *event*, a named occurrence with numbers and context attached. On the BEAM the `telemetry` library calls those parts the event name, the *measurements* and the *metadata*.#src(1) An event is not yet a log line, a metric point or a span. It is a fact handed to whatever code has registered interest in it, and that code decides what the fact becomes.

#fig(fig-signals(), caption: [One occurrence, three interpretations. A log handler writes the event as text; a metric handler adds one to a histogram bucket and forgets it; a trace handler records it as a timed node in a tree. The interpretation belongs to the handler, not to the code that emitted the event.])

This separation is the most useful idea in the field. A library knows what happened, but not whether the application wants a histogram, a structured log, a span or nothing. If it emits a neutral event and lets the application attach handlers, it stays independent of every backend.

#keyidea[An event is a fact, not a format. Logs, metrics and spans are interpretations that handlers build from facts.]

The signals are most useful together, and the standards that define them provide ways to join them. The OpenTelemetry log record reserves `TraceId` and `SpanId` fields for logs "that are part of request processing".#src(5) What joins signals is shared context, and that context has a cost. Prometheus warns that "every unique combination of key-value label pairs represents a new time series", and tells authors not to use labels for "user IDs, email addresses, or other unbounded sets of values".#src(14) A request identifier belongs on logs and spans, never on a metric label.

== Observations Report; They Do Not Decide

Telemetry reports; it does not command. A handler that sees "payment captured" must not be what marks the order paid: observation is optional, may be dropped under load, and runs code the producer did not write. Once an event drives state, every guarantee observation avoids (delivery, ordering, retry) becomes a correctness requirement. Sinal makes this its first design rule: observations "report facts and never decide them", and emitting a fact "does not certify durable state or command success".#src(25)

== Where a Telemetry Library Stops

A complete pipeline has more stages than any one library should own: instrumentation in the producer, dispatch to the registered handlers, the handlers themselves, aggregation, export, and a backend that stores, queries and alerts.

#fig(fig-layers(), caption: [The stages of a telemetry pipeline. Sinal covers instrumentation, dispatch and handling. Aggregation, export and the backend belong to adapters and applications.])

Sinal stops at the handler. Its README says it "does not provide an exporter, metric aggregation, durable delivery, remote trace propagation",#src(24) and its design assigns them to adapters, each of which owns its export transport, retry and retention and bounds its own memory and recovery policy.#src(25) What it adds instead are types on the events and explicit control over where handlers run and how long they live, the subjects of the chapters that follow.

// ═════════════════════════════════════════════════════════════
= A Shared Registry, Typed
// ═════════════════════════════════════════════════════════════

#opening[On the BEAM almost every library that reports what it does reports it the same way: through one small Erlang library called `telemetry`, whose handler table is shared by the whole node. Phoenix and Plug emit through it; metrics reporters, loggers and OpenTelemetry bridges attach to it. Sinal builds on that registry rather than replacing it. This chapter explains the registry's handler model and the one thing Sinal adds to the events themselves: types.]

== The Handler Model

`telemetry` describes itself as "a lightweight library for dynamic dispatching of events, with a focus on metrics and instrumentation".#src(1) A producer calls `telemetry:execute/3` with a name, a map of measurements and a map of metadata. Any process can attach a handler function to one or more names. There is no schema and no central list of events: an event exists because some code emits it and some other code attaches to its name. Phoenix's names follow a library, component, phase pattern, such as `[phoenix, endpoint, stop]`.#src(19)

#fig(fig-anatomy(), caption: [The anatomy of a telemetry event. The name is a list of atoms and selects handlers by exact match. Measurements carry the numbers a metric would aggregate; metadata carries the context to group or filter by.])

Two rules define the model. First, "all the handlers are executed by the process dispatching event", synchronously on each `execute` call;#src(2, 1) emitting costs a lookup and a function call per handler, with no message passing, but a slow handler slows the producer. Second, if a handler "fails (raises, exits or throws) then the handler is removed and a failure event is emitted".#src(2) The producer never sees the exception, and a handler that would fail on every event stops costing anything after the first.

Because the registry is shared, a metrics package can observe an HTTP client without either knowing the other. `Telemetry.Metrics`, the common Elixir interface for declaring metrics, is built this way: it defines counters, sums, summaries and distributions over events, and "reporters provide the actual implementation for these aggregations".#src(18)

Other runtimes converged on the same shape. Node's `diagnostics_channel` provides "named channels to report arbitrary message data for diagnostics purposes"; publishing triggers handlers "synchronously", and a handler that throws raises an `uncaughtException` instead of being removed.#src(15) Rust's `tracing` routes structured spans and events to a subscriber, records typed key–value fields, and its `#[instrument]` attribute "will create and enter a span" around a function.#src(16) OpenTelemetry's SDK calls span processors "synchronously on the thread that started the span".#src(6) Everywhere, observers run in the emitter's thread of control; the ecosystems differ in how they treat a failing observer and in whether events carry types.

== Typed Events

The native registry has no types: a producer writes a map, a handler written a year later reads a key, and a renamed key silently breaks the handler. OpenTelemetry addresses the same problem with *semantic conventions*, documents that fix attribute names and meanings, such as the stable `http.server.request.duration` histogram that requires `http.request.method`.#src(9) Conventions are checked by review.

Sinal moves the contract into the type system. An `Event(measurements, metadata)` "pairs the native event name with two `Fields` codecs",#src(24) and the same value is shared by producers and observers, so both are checked by the compiler:

#codefile("observe a typed event, from Sinal's README")[
```rust
let finished =
  sinal.event(
    ["request", "finished"],
    fields.int("duration_ms"),
    fields.string("route"),
  )
let attachment =
  sinal.observe(finished, fn(_duration_ms, _route) {
    // Runs in the emitting process, before `emit` returns.
    Nil
  })
sinal.emit(finished, 42, "/users")
```
]

The codec sits exactly at the native boundary. Emitting encodes Gleam values into ordinary maps, so Erlang and Elixir handlers see a normal telemetry event; a typed handler decodes the maps before its callback runs. Records are built by binding each field by name, which removes the silent swap of two same-typed fields that positional builders allow.#src(26)

#fig(fig-codec(), caption: [The native-map boundary. A Gleam value is encoded in the producer; a typed handler decodes the map back, or gets a classified `FieldError`. Erlang and Elixir handlers read the same map. A foreign map that disagrees with the codec fails to decode instead of reaching the typed callback.])

On a shared registry, foreign data that does not fit is inevitable: another producer uses the same name with a different shape, or an enum gains a value the codec does not list. Sinal's answer differs from the native rule. A malformed map skips that one invocation and notifies the handler's failure observer, but the handler stays attached, because the failure says something about the producer, not about the handler.#src(33) Removing it would hide every later valid occurrence; ignoring the failure silently would hide the information needed to fix the schema.#src(33) A handler that itself returns an error, or raises, is still removed: Sinal removes it and reports the failure as an event of its own.#src(26)

One resource deserves a warning. Event-name segments and field keys become atoms, and atoms "are never garbage collected"; filling the table, by default 1,048,576 atoms, crashes the VM.#src(22, 23) Sinal checks names against a grammar and expects them to be written in source; the variable part of an event belongs in metadata.#src(24)

#keyidea[The codec is the contract. Producers encode through it, typed handlers decode through it, and data that does not fit is classified and skipped without removing the handler.]

// ═════════════════════════════════════════════════════════════
= The Cost of Watching
// ═════════════════════════════════════════════════════════════

#opening[Observation is never free, and on the BEAM its price is paid in an uncomfortable place: the producer's own process, while the work it reports waits. A tracing system that slows the service it measures changes the behaviour it was meant to reveal. This chapter looks at how the field has measured and limited that cost, and at how Sinal keeps its own diagnostics from becoming load.]

== What Dapper Measured

The classic study is Google's Dapper paper of 2010.#src(11) One of Dapper's design goals was low overhead, because "in some highly optimized services even small monitoring overheads are easily noticeable".#src(11) Creating and destroying a root span cost 204 nanoseconds on average; annotating an unsampled span cost about 9.#src(11) The expensive part was handling every span, writing it out for collection. Dapper's answer was sampling: its first production version traced "one sampled trace for every 1024 candidates".#src(11)

#fig(chart-dapper(), caption: [Dapper's measured cost of tracing a web search cluster at different sampling rates (Table 2 of the paper#[#src(11)]). Tracing every request raised average latency by 16.3 %; at 1/16 and below the effect was within the experimental error.])

The lesson generalizes: creating an observation is cheap, while *doing something* with every observation is what hurts. A system can do less of it, by sampling, or move it out of the producer's path. The next chapter is about the second option.

#antipattern(
  [Doing slow work inside an inline handler: an HTTP call to a metrics service, a synchronous database insert, a call to a busy process.],
  [The handler runs in every process that emits the event, before the emit returns.#src(26) Each request pays its latency, and a slow dependency of the observer becomes a slow dependency of the service.],
  [Keep inline handlers cheap and local, or route the event to a separate process, as the `telemetry` README itself advises for blocking work.#src(1)],
)

== Diagnostics That Do Not Become Load

A telemetry library has failures of its own to report: in Sinal's case, an emitted enum value missing from its codec, or an invocation skipped because a map did not decode. Either can repeat on every occurrence, and logging each one would make "the producer's latency depend on the logger" and let "whoever triggers the condition choose the log volume".#src(32) The Erlang logger meets the same pressure with burst control, by default handling at most 500 events per 1,000 ms window and dropping the rest.#src(13)

Sinal uses a pull model. The first occurrence of each condition for an event name logs one warning; later ones only increment an exact counter, and any reader can ask for the totals whenever it likes, deriving a rate from two readings.#src(32) The hot path pays one atomic increment, the number is always exact, and Sinal needs no timer or process of its own to flush reports.#src(32)

#keyidea[A diagnostic that repeats should cost the producer an increment, not a log line. Count exactly, warn once, let readers pull.]

// ═════════════════════════════════════════════════════════════
= Bounded Forwarding
// ═════════════════════════════════════════════════════════════

#opening[When a handler is too slow to run inline, the obvious repair is to run it somewhere else: hand the event to another process and return. That introduces a queue, and every queue forces a decision about what happens when it is full. This chapter describes the three possible answers, why telemetry should choose one of them, and how Sinal lets an application move a library's handlers out of the way without the library's cooperation.]

== Three Answers to a Full Queue

The vocabulary comes from work on overloaded services. SEDA (Welsh, Culler and Brewer, 2001) built services from "a network of event-driven stages connected by explicit queues", aiming to be "well-conditioned to load".#src(12) Its queues may be finite, and when an enqueue fails an application may use "backpressure (by blocking on a full queue) or load shedding (by dropping events)".#src(12) The third answer, an unbounded queue, is the BEAM default: a mailbox has no limit, so a handler that falls behind accumulates messages until the node runs out of memory.

#fig(fig-three-responses(), caption: [Three responses to a producer that is faster than its handler. Blocking pushes the handler's pace back onto the producer. An unbounded buffer hides the problem until memory runs out. Dropping keeps the producer at full speed and makes the loss a counted number.])

For telemetry the choice is clear. Backpressure makes observation slow the work; an unbounded buffer turns a slow observer into a memory leak; dropping loses observations, but observations are reports, and a counted drop is itself an observation. Established tools agree. OpenTelemetry's batching span processor holds 2,048 spans by default, and "after the size is reached, spans are dropped".#src(6) The Erlang logger's handlers move through all three answers as their queues grow: asynchronous, then making the caller wait, then dropping new events, then flushing the queue.#src(13)

== The Application Chooses Isolation

A library cannot know whether its events need isolating; that depends on which handlers the application attaches. Sinal separates the decisions. Libraries emit through the ordinary emit. The application chooses, per event-name *prefix*, whether those events run inline, the default, or in a supervised, bounded *forwarder* process.#src(29) The most specific prefix wins, and an event that matches no route runs inline as native telemetry would run it.#src(27)

#codefile("route a library's prefix to a forwarder, from Sinal's README")[
```rust
let observations = forwarder.new(name)
let assert Ok(_) =
  static_supervisor.new(static_supervisor.OneForOne)
  |> static_supervisor.add(forwarder.supervised(observations))
  |> static_supervisor.start
// Every `sinal.emit` of an event named `my_library..` now
// returns as soon as the event is handed to the forwarder.
forwarder.route(["my_library"], observations)
```
]

#fig(fig-routing(), caption: [Longest-prefix routing. An event under `[http_gun, pool]` goes to the pool's forwarder, any other `[http_gun]` event to the HTTP forwarder, and an event that matches no prefix runs inline in the producer.])

A forwarder admits at most its capacity, 1,024 events by default, counting both queued events and the one being handled, and refuses the rest at once.#src(27) One rule matters more than any number: a refused event never falls back to running the handler inline. Fallback "would reintroduce the blocked-emitter failure the route is intended to prevent";#src(29) at the moment the forwarder is overloaded, which is when the slow handler matters most, every producer would start running it.

== Capacity Belongs to One Lifetime

A supervised forwarder can crash and restart under the same name, which raises a question most bounded queues never face: if a producer was admitted just before the crash and sends just after it, whose capacity did it use? Sinal binds admission to one running lifetime of the forwarder. A producer that was admitted by one lifetime can only ever deliver to that lifetime, so delayed work cannot spill into a fresh replacement and exceed its bound.#src(30) The counts of what was refused or lost are kept separately, by name, across lifetimes, and the next lifetime reports them when it starts.#src(27)

#fig(fig-incarnation(), caption: [Admission across a restart. Producer P was admitted by lifetime 1 and delayed; its late send can reach only lifetime 1 and never consumes lifetime 2's capacity. Producer Q emits while nothing runs and is refused. The drop counts survive the restart and are reported by the next lifetime.])

Drops are reported as an ordinary event carrying the refused, unavailable and lost counts.#src(27) The design is explicit that these are "a diagnostic count rather than a delivery receipt": a forwarder stopping does not drain its queue, and pending events are lost.#src(27)

#antipattern(
  [Treating a successful hand-off to a forwarder, or the absence of drop reports, as proof that a handler processed an event, and building export or billing on it.],
  [A hand-off means admission and send, "not completion or durable receipt"; the forwarder can die after admission, and pending events are lost at shutdown.#src(27)],
  [Use forwarding to keep slow observers out of the producer's way. When an observation must reach a backend reliably, use infrastructure that offers delivery.],
)

#keyidea[A bounded forwarder trades completeness for the producer's latency. It admits up to a capacity owned by one lifetime, refuses the rest at once, counts what it refused, and never runs a refused handler inline.]

// ═════════════════════════════════════════════════════════════
= Handlers That Die With Their Owners
// ═════════════════════════════════════════════════════════════

#opening[A handler in the native registry lives until someone detaches it. That suits a handler attached once at application start and is dangerous for everything else. This chapter explains why cleanup inside the attaching process cannot fix the problem, and the idea at the centre of Sinal's design: every handler belongs to the process that attached it, and dies with it.]

== Why Handlers Outlive Their Purpose

On the BEAM, most resources that belong to a process are released when it dies. Monitors announce the death to whoever asked,#src(21) and Elixir's `Registry` removes entries on its own: "If the process crashes, the keys associated to that process are automatically removed."#src(20) The telemetry handler table is not like that. A test that attaches a handler and crashes leaves it behind; so does a request process killed by a timeout. The handler keeps running, and its closure keeps alive whatever it captured.

Cleanup code in the attaching process cannot fix this in general. An exit signal from a linked process, a supervisor shutdown or a kill terminates a process without running its cleanup,#src(28) and a `kill` "cannot trap the exit signal and will unconditionally terminate".#src(21) Elsewhere this is left to discipline: in OpenTelemetry Java, "failure to call Scope.close() is an error and may cause memory leaks".#src(10) As Sinal's decision record puts it, "only another process can observe that exit, so the choice was which process".#src(28)

#fig(fig-leak(), caption: [A handler's lifetime. Natively, a killed process's handler stays in the table, closure and all. Sinal keeps its handlers in a table of its own: an emit skips a handler whose owner has exited, and a watcher process (the janitor) monitors every owner and removes its handlers when it exits, for any reason.])

== Ownership as the Default

Sinal's rule is short: "Every registration belongs to the process that made it, its owner"; "there is no unowned registration".#src(28) Sinal records its handlers and their owners in a table of its own, and the shared registry holds one Sinal handler per event name, the *bridge*, which runs the handlers of that event. The bridge skips a handler whose owner is not alive, and a watcher in Sinal's own OTP application monitors each owner and removes its handlers when it exits for any reason.#src(26) The owner is always the calling process, never an argument, so a handler that must live as long as the application is attached by a long-lived supervised process.#src(28)

Detaching likewise names one particular registration, so a stale handle cannot remove a newer handler that reuses its identifier.#src(26) And temporary subscriptions become safe: observers attached around a piece of work disappear even if the work kills the process.#src(26)

#keyidea[A handler should die with the process that wanted it. Sinal makes ownership the default: the caller owns what it attaches, and its exit, however it happens, removes it.]

#antipattern(
  [Attaching a long-lived handler from a process that returns once setup is done, such as a short-lived task or a script's entry point.],
  [The handler belongs to that process, so it is detached when the process exits and the application silently stops observing.],
  [Attach from a process whose lifetime matches the handler's, such as an actor started with the application; Sinal's README shows a handler attached in an actor's initializer.#src(24)],
)


// ═════════════════════════════════════════════════════════════
= Spans, Context and Correlation
// ═════════════════════════════════════════════════════════════

#opening[A single event says that something happened; a span says that something took time. Connecting spans and events into a story needs context: an identity that ties occurrences together. This chapter describes spans as the BEAM and OpenTelemetry define them, how context travels between threads and processes, and Sinal's two ideas here: span handlers can be moved like any other, and correlation is one opaque value carried explicitly.]

== The Span Protocol

Dapper made the span the unit of tracing.#src(11) OpenTelemetry standardized its shape: a name, start and end timestamps, attributes, events, the parent span's identifier, and a span context with a 16-byte trace id and an 8-byte span id that must propagate to children and across process boundaries.#src(4) The BEAM's `telemetry` has a smaller protocol: a span "will generate a start event and a stop or exception event", with durations from a monotonic clock, a span context added to the metadata, and the original error re-raised on failure.#src(1, 2)

#fig(fig-span(), caption: [The span protocol. The producer reads the clock and creates a fresh context, emits start, runs the work, and emits at most one terminal event: stop with the duration and stop metadata when the work returns, or exception with the start metadata and the exception, followed by the re-raise, when it raises a catchable exception. A producer killed after start emits neither.])

Sinal gives the protocol types: start metadata, extra stop measurements and stop metadata each have a codec, and the work returns its result together with what the stop event should record.

#block(breakable: false)[#codefile("a span around a query, from Sinal's usage examples")[
```rust
let query =
  span.define(
    ["db", "query"],
    start_metadata: fields.string("sql"),
    stop_measurements: fields.empty(),
    stop_metadata: fields.int("rows"),
  )
span.run(query, sql, fn() {
  let rows = run_query(sql)
  span.Completion(
    result: rows,
    measurements: Nil,
    metadata: list.length(rows),
  )
})
```
]]

The native span context is a fresh value per call. It lets a handler pair a stop with its start, and nothing more: it "supplies equality rather than trace parentage", and nested spans imply no parent–child relationship.#src(26)

== Measure Here, Dispatch There

Sinal's spans used to delegate to the native span function, which runs every handler in the producer. The result was that an application could route a library's prefix to a forwarder, yet the library's span events still ran inline, "and a slow handler ran inline twice per call".#src(31) The reason for keeping spans native, that start and stop must share a process to measure a duration, "holds for the measurement and not for handler dispatch".#src(31)

#fig(fig-span-routing(), caption: [Span dispatch before and after. Natively, start and stop handlers run in the producer whatever the routes say. Sinal reads the clocks and runs the work in the producer, and dispatches start and stop like any event, so a routed prefix moves span handlers into its forwarder.])

Sinal therefore reproduces the native span protocol and routes each event as an ordinary emit would. The cost is stated plainly: a full forwarder drops a span event like any other, "so a handler can see a start without its stop".#src(31)

== How Context Travels

Tracing systems differ most in how they carry context. Dapper attached it to thread-local storage.#src(11) OpenTelemetry allows "either explicit or implicit" use depending on the language;#src(7) Java's default storage is thread-local.#src(10) Go takes the explicit road: pass a `Context` "explicitly to each function that needs it".#src(17) On the BEAM the implicit store is the process dictionary, and OpenTelemetry's Erlang SDK keeps the current span there, noting that this "isn't possible when crossing processes", so "the context must be manually passed as a variable".#src(8)

#fig(fig-context(), caption: [Three ways to carry context. Thread-local storage and the process dictionary stop at a thread or process boundary unless something copies them. An explicit value travels with the call or the event itself, the only form that survives a hop into a forwarder.])

A forwarder is such a hop: its handlers run "without the producer's process-local context".#src(24) Anything that must reach them has to travel in the event.

== Correlation

Distributed tracing's standard identifier is the W3C Trace Context `traceparent` header: a version, a 16-byte trace id, an 8-byte parent id and trace flags.#src(35) It is designed for trace trees, and every participant must understand spans, parents and sampling.

Sinal chose a smaller, more general contract: one opaque *correlation* value, a bounded UTF-8 string carried in a shared metadata field. It "lets applications reuse business identifiers without package-specific join tables, while a W3C trace identifier fits the same representation"; full parent–child propagation is left to a future tracing adapter.#src(34) An application can take an identifier verbatim from a request, derive a stable one from its own key, or generate a random one with the shape of a trace id.#src(26) Each library accepts the value where work starts and copies it into every event it emits.#src(26)

#fig(fig-correlation-flow(), caption: [One correlation across five packages. The application passes its ticket's correlation into each call, and every package copies it into the metadata of its own events. A reader follows the ticket by filtering on one key, without a join table between the packages' own identifiers. Event labels are illustrative.])

#keyidea[Context does not cross a process boundary unless it is carried. Sinal carries one opaque, bounded correlation in the event itself, which fits a trace id but does not imply a trace tree.]

// ═════════════════════════════════════════════════════════════
= Telemetry in Production
// ═════════════════════════════════════════════════════════════

#opening[The ideas of the earlier chapters meet in a running node. This short chapter sketches how an application on the BEAM typically wires its telemetry, and collects the failures that recur in production.]

== A Typical Arrangement

Libraries emit events wherever work happens and never decide what becomes of them. The application, at boot, attaches its observers from processes in its own supervision tree: Phoenix's guide describes a telemetry supervisor that starts a poller for periodic measurements and declares the metrics its reporters compute.#src(19) Reporters aggregate inline, because incrementing a counter is cheap; exporters that batch and send data elsewhere run apart from the producers, with bounded queues that drop when full.#src(6) In Sinal's terms, cheap observers stay inline, slow ones sit behind a routed forwarder, and both are owned by long-lived processes.

#fig(fig-deployment(), caption: [A typical arrangement on one node. Libraries and application code emit typed events into the shared registry. A cheap metrics reporter runs inline; a routed prefix sends slower handlers, such as trace and log exporters, to a forwarder. Everything that observes is started by the application's supervisor at boot; the backends belong to adapters and operations.])

== What Goes Wrong

- *A slow handler slows the service.* Handlers run in the emitting process;#src(2) one blocking call in an observer is paid by every request.
- *A handler disappears quietly.* A native handler that raises once is detached for good, with one logged error and a failure event;#src(2) a Sinal handler is removed the same way, under Sinal's own failure event.#src(26) Without an observer of those events, a metric simply stops.
- *Cardinality explodes.* A per-request identifier on a metric label creates a series per request.#src(14) OpenTelemetry's HTTP conventions require routes, not raw paths, for this reason.#src(9)
- *Atoms run out.* Event names or keys built from input grow the atom table until the VM crashes.#src(22, 23)
- *Handlers leak.* Natively, a handler attached by a process that dies stays attached for the life of the node.
- *Overload drops observations.* Every bounded stage, from span batchers to forwarders, sheds load when full;#src(6, 12) the drop counts are what tell an operator it happened.
- *Context is lost at a process boundary.* Anything kept in the process dictionary is gone in a spawned process or a forwarder.#src(8)

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion]
// ═════════════════════════════════════════════════════════════

#opening[Observation is most valuable when it is everywhere, and most dangerous when it can slow, leak into or change the work it observes. The BEAM's shared telemetry registry resolves half of that tension well: one registry, neutral events, handlers chosen by the application. Sinal keeps that registry and works on the other half.]

It adds types at the native boundary, so producers and observers agree through the compiler while Erlang and Elixir code see ordinary maps, and foreign data that does not fit is skipped without removing the handler. It gives the application, not the library, the choice of where handlers run, with bounded forwarders that shed load rather than block and never fall back to running a refused handler inline; spans follow the same routes because measuring and dispatching are separate concerns. It makes ownership the default, so a handler dies with the process that wanted it. And it carries correlation explicitly, as one opaque value in the event. Each of these keeps operational limits visible: in the design's words, "a convenient constructor does not imply delivery, quiescence or durability".#src(25)

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Bracketed numbers in the text, such as #src(2), point to these entries. Claims about Sinal describe its `main` branch at the time of writing, Sinal 0.3.0.
]

#let works = (
  ("telemetry README (v1.4.2)", "beam-telemetry/telemetry on GitHub", "https://github.com/beam-telemetry/telemetry/blob/7baf8085e406d5ae9e43b284d7c866742ae04b28/README.md"),
  ("telemetry.erl (v1.4.2)", "beam-telemetry/telemetry on GitHub", "https://github.com/beam-telemetry/telemetry/blob/7baf8085e406d5ae9e43b284d7c866742ae04b28/src/telemetry.erl"),
  ("Observability primer", "OpenTelemetry documentation", "https://opentelemetry.io/docs/concepts/observability-primer/"),
  ("Overview", "OpenTelemetry Specification", "https://opentelemetry.io/docs/specs/otel/overview/"),
  ("Logs Data Model", "OpenTelemetry Specification", "https://opentelemetry.io/docs/specs/otel/logs/data-model/"),
  ("Tracing SDK — Span processor and batching processor", "OpenTelemetry Specification", "https://opentelemetry.io/docs/specs/otel/trace/sdk/"),
  ("Context", "OpenTelemetry Specification", "https://opentelemetry.io/docs/specs/otel/context/"),
  ("Erlang/Elixir instrumentation — Cross-process propagation", "OpenTelemetry documentation", "https://opentelemetry.io/docs/languages/erlang/instrumentation/"),
  ("Semantic conventions for HTTP metrics", "OpenTelemetry Semantic Conventions", "https://opentelemetry.io/docs/specs/semconv/http/http-metrics/"),
  ("Java API — Context", "OpenTelemetry documentation", "https://opentelemetry.io/docs/languages/java/api/"),
  ("Dapper, a Large-Scale Distributed Systems Tracing Infrastructure", "Sigelman et al., Google Technical Report dapper-2010-1", "https://research.google/pubs/dapper-a-large-scale-distributed-systems-tracing-infrastructure/"),
  ("SEDA: An Architecture for Well-Conditioned, Scalable Internet Services", "Welsh, Culler and Brewer, SOSP 2001", "https://www.cs.princeton.edu/courses/archive/fall15/cos518/papers/seda.pdf"),
  ("Logging — Protecting the handler from overload", "Erlang/OTP Kernel User's Guide", "https://www.erlang.org/doc/apps/kernel/logger_chapter.html"),
  ("Metric and label naming — Labels", "Prometheus documentation", "https://prometheus.io/docs/practices/naming/"),
  ("Diagnostics Channel", "Node.js API documentation", "https://nodejs.org/api/diagnostics_channel.html"),
  ("tracing (crate documentation, v0.1.44)", "docs.rs", "https://docs.rs/tracing/latest/tracing/"),
  ("context", "Go standard library documentation", "https://pkg.go.dev/context"),
  ("Telemetry.Metrics (v1.2.0)", "HexDocs", "https://telemetry-metrics.hexdocs.pm/Telemetry.Metrics.html"),
  ("Telemetry", "Phoenix Guides", "https://phoenix.hexdocs.pm/telemetry.html"),
  ("Registry", "HexDocs (Elixir)", "https://elixir.hexdocs.pm/Registry.html"),
  ("Processes — Monitors; Sending exit signals", "Erlang Reference Manual", "https://www.erlang.org/doc/system/ref_man_processes.html"),
  ("System Limits — Atoms", "Erlang System Documentation", "https://www.erlang.org/doc/system/system_limits.html"),
  ("gleam/erlang/atom (gleam_erlang v1.3.0)", "HexDocs", "https://gleam-erlang.hexdocs.pm/gleam/erlang/atom.html"),
  ("Sinal README", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/README.md"),
  ("Sinal design: typed native telemetry", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/design/design.typ"),
  ("Sinal design: Observation", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/design/observation/design.typ"),
  ("Sinal design: Forwarding", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/design/forwarding/design.typ"),
  ("Decision: Bind every registration to its owner", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0016-bind-every-registration-to-its-owner-through-sinals-janitor.md"),
  ("Decision: Let applications select forwarding routes by prefix", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0003-let-applications-select-forwarding-routes-by-prefix.md"),
  ("Decision: Isolate admission by forwarder incarnation", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0008-isolate-admission-by-forwarder-incarnation.md"),
  ("Decision: Dispatch span events through routes", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0018-dispatch-span-events-through-routes.md"),
  ("Decision: Count diagnostics and read them on demand", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0019-count-sinal-diagnostics-and-read-them-on-demand.md"),
  ("Decision: Retain a handler after a decode failure", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0004-retain-a-handler-after-decode-failure.md"),
  ("Decision: Share one opaque correlation value", "gleam-dream/sinal on GitHub", "https://github.com/gleam-dream/sinal/blob/main/docs/adr/0007-share-one-opaque-correlation-value.md"),
  ("Trace Context (Level 1), W3C Recommendation, 23 November 2021", "W3C", "https://www.w3.org/TR/trace-context/"),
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
