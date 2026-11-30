#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Owned Exchanges: HTTP Gun and the Discipline of the Outbound Call",
  short-title: "Owned Exchanges")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 24mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · HTTP", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Owned\ Exchanges]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      HTTP Gun and the Discipline\ of the Outbound Call]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Wires · Pools · Bodies · Deadlines · Evidence · Destinations · Identity · Cassettes", fill: rgb("#8796ad"), size: 5.2pt, tracking: 0.24em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on outbound HTTP", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Owned Exchanges]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Connections, bodies, deadlines and evidence\ in the HTTP Gun client]
    #v(10mm)
    #box(width: 50mm, title-mark())
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Describes HTTP Gun 0.4.0 at `origin/main`. Code samples are Gleam, typeset with Rust syntax highlighting.])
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
= One Meaning, Several Wires
// ═════════════════════════════════════════════════════════════

#opening[An HTTP client looks like a function: give it a request, get back a response. Underneath sit two different things. One is a set of meanings — what a method promises, what a status says, which requests may be repeated — that has changed little in thirty years. The other is the wire that carries those meanings as bytes, and it has been rebuilt twice. Most hard questions a client must answer, about connections, waiting, failure and retry, come from the gap between the two.]

== Semantics Are Not a Wire Format

The current standards split HTTP in two on purpose. RFC 9110 defines the semantics: methods, status codes, header fields, and properties of methods such as safety and idempotency; all three major versions of HTTP rely on it.#src(1) The wire formats live apart: RFC 9112 for HTTP/1.1's text messages, RFC 9113 for HTTP/2's binary frames, RFC 9114 for HTTP/3 over QUIC.#src(2, 3, 4)

The split tells a client author which decisions belong where. Whether `POST` may be sent twice is a semantic question with one answer on every wire.#src(1) Whether a request can share a connection, whether a lost packet stalls it, and how the client learns that a server is going away are wire questions, and each version answers them differently.

#fig(fig-wires(), caption: [One set of meanings over three wires. HTTP Gun sits above the two wires the Erlang client Gun implements; HTTP/3 is outside it. Above it, what a status means and whether to retry stay with the application.])

== Head-of-Line Blocking, Three Times

HTTP/1.1 keeps connections open by default, so one connection carries many exchanges in turn. It also allows pipelining several requests before reading responses, but the server must answer them in order, so one slow response holds up the rest.#src(2) RFC 9113 calls this application-layer head-of-line blocking.#src(3) Without multiplexing, clients open several connections to the same server instead, which RFC 9114 notes wastes network capacity because TCP does not share congestion control across them.#src(4)

HTTP/2 multiplexes: each exchange is a *stream*, and frames from many streams interleave on one connection.#src(3) That moves the block down a layer. TCP delivers one ordered byte stream, so a lost packet stalls every stream until it is retransmitted, and RFC 9113 says plainly that it does not address TCP head-of-line blocking.#src(3, 4) HTTP/3 moves streams into the transport: QUIC is reliable per stream, so loss on one does not stop the others.#src(4)

#fig(fig-hol(), caption: [Where each wire blocks. HTTP/1.1 serialises exchanges on a connection; HTTP/2 interleaves streams over one TCP byte order, so one loss stalls them all; HTTP/3 delivers each QUIC stream on its own.])

A multiplexed connection also needs a way for a receiver to slow one stream without stopping the others. HTTP/2 uses flow-control windows: the receiver advertises how many octets it will accept per stream and per connection, and widens the window as it consumes.#src(3) A server can also cap how many streams a client opens at once; RFC 9113 recommends allowing at least 100.#src(3) Chapter two returns to the same question one level up: inside a client, who decides when the next bytes may arrive?

== Where HTTP Gun Stands

HTTP Gun is a Gleam client for Erlang/OTP applications.#src(35) It parses nothing itself: the wire belongs to Gun, the Erlang client from Nine Nines, which speaks HTTP/1.1, HTTP/2 and WebSocket.#src(11) HTTP Gun keeps every policy decision in Gleam and deliberately owns no retry, no redirect following, no cookie store and no provider semantics; redirects and status codes come back to the application as data.#src(35, 36)

What is left is narrow and deep. One request becomes one *exchange* with an owner, a deadline, a destination it was allowed to reach, an account of whether it may have reached the peer, and, in tests, a faithful recording. The rest of this booklet takes those properties one at a time.

// ═════════════════════════════════════════════════════════════
= Connection Pools and Streams
// ═════════════════════════════════════════════════════════════

#opening[Opening a connection costs a name lookup, a TCP handshake and usually a TLS handshake. Keeping connections open avoids that cost, but then the client must decide which request gets which connection, how many to keep, in what order waiting requests are served, and whether an idle connection is still alive. That set of decisions is the connection pool. Once a connection carries a response, a second question follows: who sets the pace at which its bytes arrive?]

== What Every Pool Decides

A pool is keyed by *origin*: scheme, host and port. Finch, the Elixir client, keeps one pool per `{scheme, host, port}`, with several connections for HTTP/1 and a single multiplexed connection per shard for HTTP/2.#src(21) Go's transport caches connections for reuse and can cap them per host, blocking new dials at the limit.#src(15) Mint, at the other extreme, is a connection value with no process at all, and leaves pooling to a layer built on top.#src(20)

Every design settles four things: the unit of capacity (a whole connection for HTTP/1.1, a stream for HTTP/2), the order of waiting requests, how many connections to prepare at once, and how to know an idle connection still works.

== Lanes, Leases and Order

HTTP Gun queues waiting requests in one first-in-first-out *lane* per origin. A request never overtakes an earlier one in its own lane, but a lane whose head is waiting for a connection blocks only itself; the pool moves on to other origins.#src(36) A running exchange holds a *lease*: an exclusive HTTP/1.1 connection, since HTTP Gun does not pipeline, or one HTTP/2 stream within the server's advertised limit.#src(36) Node's undici makes the same HTTP/1.1 choice by default, allowing one request at a time per connection and advising pipelining only for trusted servers.#src(25)

#fig(fig-lanes(), caption: [A pool by origin. Each origin has its own FIFO lane. The first lane's head waits for a connection, which blocks only that lane; the second holds a stream on a shared HTTP/2 connection; the third reuses an idle HTTP/1.1 connection.])

Bursts to a new origin expose a subtle ordering problem. If a pool prepares one connection at a time, the tenth request waits for nine handshakes. If it prepares one per waiting request and binds each connection to the request that started it, a later request with a fast handshake overtakes an earlier one with a slow handshake. HTTP Gun prepares one connection per waiting request but binds none of them: the head of the lane takes whichever becomes ready first, so order holds and the burst is not serialised.#src(43)

== Stale Connections and Graceful Goodbyes

An idle connection may have been closed by the server, a load balancer or a NAT table while it sat in the pool. Many clients answer by retrying: OkHttp silently recovers from stale pooled connections by default, and Go retries an idempotent request after a network error on a connection that had worked before.#src(24, 15) HTTP Gun never resends a request, so it checks first: before reusing an idle HTTP/1.1 connection it asks Gun whether the connection is still in a connected state, and discards it before handing it any request if not.#src(36) The check is a point-in-time observation; a peer can still close a moment later, and that failure is reported rather than hidden.#src(36)

HTTP/2 gives servers a graceful exit. A GOAWAY frame names the highest stream the server may have processed; streams above it were not processed and can be retried safely on a new connection.#src(3) A client that learns a connection is going away should stop placing new streams on it and let the streams it carries finish. Chapter four shows how that signal becomes evidence a caller can act on.

== Streaming: Push, Pull and the Unbounded Mailbox

A response body can be larger than memory or slower than patience: a file download, a database export, a language model streaming tokens as server-sent events. Streaming well means letting the reader set the pace. On the BEAM, a socket belongs to a process and data arrives as messages in that process's mailbox. Gun follows this model: each connection is a process, and it sends response events to the process that owns it or to one named per request.#src(10, 9) The tempting design for streaming is a forwarder that passes each chunk on to the reader. It works until the reader is slower than the network, and then the reader's mailbox, which has no bound, grows with every chunk. Reactive Streams, the JVM standard for asynchronous streams, states the principle: backpressure exists so that the queues between producer and consumer can be bounded and the receiver "is not forced to buffer arbitrary amounts of data".#src(26)

Gun offers the mechanism: a per-request flow value lets its owner grant permission for a number of data messages at a time; flow control is off by default.#src(9) HTTP Gun keeps exactly one such permission outstanding. Each response has its own process with a small bounded queue, and that process asks Gun for the next data event only when its queue is empty and a reader is waiting.#src(36) Bytes are pulled, never pushed.

#fig(fig-backpressure(), caption: [Two ways to move a body. Forwarding pushes chunks at network speed into an unbounded mailbox. Demand keeps one permission outstanding and a bounded queue, so a slow reader slows the transfer instead of growing memory.])

The design is careful about what this bounds. The queue of retained bytes is limited before each chunk is kept, but a permission counts messages, not bytes, so nothing here bounds the allocations inside the parser or the TLS stack.#src(36) Naming which resource each limit governs, and claiming no more, is part of the discipline.

== One Owner, One Reader

Only the process that opened a response may read it; a read from any other process fails, and copying the body handle does not transfer ownership.#src(36) The opener is monitored for the body's whole life, so its death closes the exchange and releases its connection or stream. Applications that stream in the background open the request inside the worker that will read it.

#codefile("reading a stream, scoped")[
```rust
use response <- http_gun.with_response(client, req, on_failure)
count_bytes(response.body)  // closed when this returns
```
]

A reader may also wait with a local limit and give up without ending the stream. That raises a quiet hazard: if the response process sends a chunk just after the reader stopped waiting, the chunk is dropped and the next read would skip it. HTTP Gun's answer avoids a round trip per chunk: each read carries the count of chunks the reader has received, and the response process resends the last chunk when the count shows it never arrived.#src(46)

#keyidea[Capacity is a connection for HTTP/1.1 and a stream for HTTP/2, and an idle connection is checked before use rather than retried after. One process owns each response and one reads it; bytes are pulled into a bounded queue, never pushed into a mailbox.]

// ═════════════════════════════════════════════════════════════
= Deadlines, Timeouts and Cancellation
// ═════════════════════════════════════════════════════════════

#opening[A timeout says how long one step may take. A deadline says when the whole operation must be over. Clients usually offer many of the first and none of the second, so a call can wait forever in a place no timeout covers. HTTP Gun takes the opposite position: every call has a finite deadline, and the calling process enforces it itself.]

== Two Kinds of Time Bound

The gRPC documentation draws the line: a timeout is the maximum duration a call may take; a deadline is "a point in time past which a client is unwilling to wait", and a timeout becomes a deadline by adding it to the start time.#src(17) Google's SRE book adds why it matters in production: a request with no deadline, or a very long one, can keep consuming server resources after the problem that caused it has passed, and servers should propagate one absolute deadline through every downstream call rather than invent new ones.#src(18) Go's `context` package is that idea as an API: deadlines and cancellation travel across call boundaries, and cancelling a context cancels everything derived from it.#src(16)

Yet most clients default to no overall bound at all.

#figure(kind: table, supplement: "Table", placement: auto, caption: [The bound on a whole call when the caller sets nothing.],
  table(
    columns: (20%, 1fr, 9%),
    table.header[Client][Default whole-call bound][Ref.],
    [Go `net/http`], [None; `Client.Timeout` zero means no timeout.], [#src(15)],
    [Rust `reqwest`], [None; `timeout()` is unset.], [#src(23)],
    [OkHttp], [None; `callTimeout` 0. Connect, read and write timeouts still apply.], [#src(24)],
    [Finch], [`request_timeout` infinite; each received chunk bounded at 15 s.], [#src(21)],
    [gRPC], [No deadline.], [#src(17)],
    [HTTP Gun], [30 s from the call. A call may choose another finite bound; none is unbounded.], [#src(42)],
  ))

== The Clocks of One Exchange

A single exchange runs under several clocks, and each answers a different question. The connect budget bounds name lookup, TCP and TLS for a new connection. The pool wait bounds how long a request queues for capacity. The idle bound runs only while a reader waits for bytes and resets on every event. Above them, the request deadline spans the whole call, from entry until the response is consumed, and caps every phase inside it. It bounds the HTTP exchange, not the reader: once HTTP has completed in time, the retained bytes and trailers stay readable after the deadline passes.#src(36)

#fig(fig-clocks(), caption: [The clocks of one exchange. Phase timeouts bound the pool wait, the connection and each idle read; the request deadline spans the whole call and caps every phase inside it, though a response HTTP completed in time stays readable after it.])

== Enforcing a Deadline from the Caller's Side

A deadline enforced by the process you are waiting on fails exactly when that process is in trouble. If a client's internal worker enforces deadlines, a worker that is alive but stuck — behind a slow synchronous event handler, say — holds every caller past every timeout.#src(42) HTTP Gun moves enforcement to the caller: the calling process waits until the deadline plus a short grace, and if no answer has come, it returns the timeout itself, marked as possibly sent, because the process it was waiting on may already have issued the request.#src(42)

Walking away creates a second problem: the late reply. Erlang met it in `gen_server:call`, where a reply arriving after a timeout landed in the caller's mailbox and stayed there.#src(13) OTP 24 introduced *process aliases*: an address that can be deactivated, after which messages sent to it are dropped before they reach any queue.#src(12, 13) HTTP Gun creates an alias for each call and deactivates it however the wait ends, so an abandoned call leaves nothing behind.#src(42)

#fig(fig-caller-deadline(), caption: [A caller enforcing its own deadline. The process it waits on is alive but stuck. At the deadline plus a grace the caller returns a timeout and deactivates its alias; the late reply is dropped by the runtime.])

The same principle removed a timer one layer down: Gun's own 15-second closing timer, which cut streamed responses that announced `connection: close`, is off, so a call ends only at its own deadline, idle bound, cancellation or completion.#src(9, 45)

== Cancellation

Per-call settings live in *views*, cheap copies of the client handle. Cancellation is a token whose life is a process: cancelling it ends the process, and every request watching it sees the death. A view can hold several tokens, so a library that borrows an application's client can add its own cancellation without removing the application's.#src(36) Cancellation is local; it never rolls back what a server may already have done.

#keyidea[Every call has a finite deadline, enforced by the process that waits, with a disposable reply address. No lower layer's timer may end a call the caller still wants.]

// ═════════════════════════════════════════════════════════════
= Did It Leave? Retries and Idempotency
// ═════════════════════════════════════════════════════════════

#opening[When a request fails, the first question is not why. It is whether the server might have acted on it. A request that never left can be sent again, whatever it was. One that may have arrived can be repeated only if repeating it does no harm. Clients that retry on their own answer this for the application, often without enough information.]

== What the Standards Say

RFC 9110 calls a method *idempotent* when repeating it has the same intended effect as sending it once; PUT, DELETE and the safe methods (GET, HEAD, OPTIONS, TRACE) qualify, and a client should not automatically retry a non-idempotent request unless it knows the request was never applied.#src(1) HTTP/2 supplies two exact signals of non-processing: streams above a GOAWAY's last stream identifier, and the `REFUSED_STREAM` error; such requests "have not failed" and may be retried automatically.#src(3)

For operations that are not idempotent, the industry answer is the *idempotency key*. The client sends a unique key with the request; the server stores the result of the first execution under it and returns that result to retries with the same key, as Stripe's API does.#src(31) The IETF is standardising an `Idempotency-Key` header for the same purpose.#src(30)

== Retries in Production

Retries are, in Marc Brooker's word, "selfish": each one spends more of a server's capacity to improve one request's odds, and when failures come from overload they amplify load and delay recovery.#src(19) Retries at several layers multiply, so AWS's practice is to retry at a single point in the stack, with exponential backoff and jitter to spread attempts in time.#src(19) The SRE book describes the same amplification as a path to cascading failure.#src(18)

#figure(kind: table, supplement: "Table", placement: auto, caption: [What clients retry without being asked.],
  table(
    columns: (17%, 1fr, 9%),
    table.header[Client][Automatic retry][Ref.],
    [Go `net/http`], [Idempotent requests, after a network error on a previously used connection.], [#src(15)],
    [OkHttp], [Unreachable addresses and stale pooled connections, silently.], [#src(24)],
    [Req], [GET and HEAD on 408, 429, 500, 502, 503 and 504, up to 3 times, honouring `Retry-After`.], [#src(22)],
    [HTTP Gun], [Nothing. Gun's own automatic reconnection is turned off.], [#src(36)],
  ))

== Submission Evidence

HTTP Gun refuses to guess. Instead of retrying, it attaches *submission evidence* to every failure: `NotSent` when the request failed before it was handed to the wire, so resending cannot duplicate an effect, and `MaybeSent` afterwards, because the request may have been written and processed.#src(36) The boundary is drawn conservatively: handing a request to the wire does not prove a byte was written, so everything after it is `MaybeSent` unless something proves otherwise.

#fig(fig-evidence(), caption: [The one line that matters for retry. Failures before the request is handed to the wire cannot have reached the peer; failures after it may have. The single exception is a connection that is already closing.])

There is one such proof. After a server's GOAWAY, Gun answers any new request on that connection with a `closing` error, without writing a byte of it, and reports that reason for nothing else. HTTP Gun therefore reports that refusal as `NotSent`.#src(44) It matters most exactly when a server is being redeployed: the requests that hit a draining connection are the ones a caller most needs to resend, and evidence lets it resend even a POST.

A small helper combines evidence with the caller's knowledge of the request. Refused, malformed and cancelled requests are never worth repeating; transient failures are, if not sent or if the caller declares the request idempotent.#src(36) The failure also keeps any status and headers already received, so a rate-limited reply still says when to try again.#src(36) Backoff, budgets, idempotency keys and reconciliation stay with the application, the only party that knows what the request does.

#codefile("evidence decides the retry")[
```rust
let assert Error(failure) = http_gun.send(client, req)
case error.is_retryable(failure, idempotent: False) {
  True -> retry_with_backoff(req)   // NotSent: it never left
  False -> reconcile_or_report(failure)
}
```
]

#keyidea[The client knows one thing for certain: whether the request could have left. HTTP Gun reports that, never retries on its own, and leaves meaning and policy to the code that knows what the request does.]

// ═════════════════════════════════════════════════════════════
= Destinations and Identity
// ═════════════════════════════════════════════════════════════

#opening[An HTTP client inside a server runs with that server's network position. It can reach the database, the admin port, and the cloud provider's metadata service, none of which an outside user can. When an application fetches a URL that a user chose — a webhook, an avatar, an OpenID discovery document — the user is steering that position. Server-side request forgery is the name for abusing it.]

== Server-Side Request Forgery

OWASP defines SSRF as abusing an application to reach the internal or external network or the machine itself, and notes that in the cloud it is often used to steal credentials from metadata services.#src(27) AWS serves instance metadata at `169.254.169.254` and `fd00:ec2::254`; Alibaba Cloud at `100.100.100.200`.#src(28, 29)

Checking the hostname fails twice. A public-looking name can resolve to a private address, and a name that resolved to a public address when checked can resolve elsewhere when the client connects — DNS rebinding. OWASP's advice is to validate the resolved addresses, connect to the validated address while keeping the original hostname, and not follow redirects.#src(27)

#fig(fig-ssrf(), caption: [Checking a name versus checking an answer. On the left the client validates one lookup and connects through another. On the right the client resolves once, admits the whole answer or nothing, and connects to the checked address under the original name.])

== Checked Answers

HTTP Gun builds that advice into every connection. It resolves A and AAAA records once, classifies every returned address, and refuses the whole attempt if any address breaks the policy — an allowed address in a mixed answer is not used as a fallback.#src(36, 37) It then connects to the checked address, never letting Gun resolve the name again, while the original host stays the HTTP authority and the TLS server name.#src(36) The authorisation belongs to that connection: a later DNS change does not revoke it, and every new connection is checked afresh.#src(37) It follows no redirects, so a redirect cannot route around the check.#src(35)

#figure(kind: table, supplement: "Table", placement: auto, caption: [Address classes and their default admission.#src(36)],
  table(
    columns: (16%, 1fr, 25%),
    table.header[Class][Examples][Admission],
    [Public], [Global unicast], [Admitted by default],
    [Loopback], [127.0.0.0/8, ::1], [Explicit opt-in],
    [Private], [RFC 1918 ranges, 100.64.0.0/10, IPv6 unique-local], [Explicit opt-in],
    [Reserved], [Link-local, multicast, documentation and other special ranges], [Always refused],
    [Metadata], [100.100.100.200, fd00:ec2::254], [Refused even when private is allowed],
  ))

The classes come from the address registries: RFC 1918 for private IPv4 networks and RFC 6890 for special-purpose blocks such as link-local and shared address space.#src(7, 8) The two metadata addresses need their own rule because they sit inside ranges a private deployment may otherwise allow.#src(8, 28, 29)

== Policies That Only Narrow

In a typical deployment one client serves many callers: an application talks to public APIs, to internal services, and on behalf of tenants who each have their own allowed destinations. HTTP Gun's views make that safe by intersection. A client holds a policy; each view adds one; a request must satisfy all of them, for its host and for every resolved address. A view can refuse more but never admit more.#src(36, 37) The client must admit the union of its tenants' destinations, so a caller holding the bare handle would reach the union; a client can therefore require every call to come through a view that chose a destination, and refuses calls that did not before anything is resolved.#src(36)

#fig(fig-narrowing(), caption: [One client, two tenants. The client admits the union; each tenant's view intersects it with that tenant's destinations. A call through the bare handle is refused before anything is resolved.])

== Who Is Calling? TLS and Client Identity

TLS answers two questions: is this the server I meant to reach, and, when the server asks, who is the client? The second appears wherever services authenticate each other by certificate — payment networks, government services, service meshes — and raises an operational question: where does the private key live? Every trust choice in HTTP Gun verifies the peer and its host name.#src(36) For a name, the client sends it in the Server Name Indication extension; for an IP literal it sends none, because RFC 6066 does not allow addresses there, and the certificate is checked against the address instead.#src(5, 37)

In mutual TLS the server also asks the client for a certificate, and the client proves it holds the matching private key by signing the handshake: in TLS 1.3 this is the CertificateVerify message, a signature over the handshake with the certificate's key.#src(6) HTTP Gun binds one identity to a client for its whole life. Every new connection presents the same certificate, so replacing a key file cannot silently change a running client, and rotation means starting a new client and draining the old one.#src(36)

=== Signing without the key

Many organisations keep private keys in hardware security modules or managed key services that sign on request and never release the key. OTP's TLS stack supports this: a key can be given as a signing function rather than as key material, intended for HSMs and TPMs.#src(14) HTTP Gun exposes it as a *signer*: the application supplies its certificate chain and a function that receives a typed signing request — the message, the hash and the RSA scheme — and returns a signature or a refusal.#src(41) The key never enters the HTTP client.

#fig(fig-signer(), caption: [Remote signing in a TLS handshake. The client asks an outside signer to sign the handshake and sends the result. When the signer refuses, the client ends the handshake, and the failure is reported as the client's own refusal, before anything was sent.])

The novel part is honest failure. A TLS stack turns a local signing failure into the same `handshake_failure` alert a server sends when it rejects a client, so the caller could not tell "my signer refused" from "the server refused me".#src(41) HTTP Gun marks the connection when its signer refuses and reports a failed opening handshake with that mark as the client's own refusal, not sent and not retryable: asking the signer again would only repeat the refusal, and the application, which owns the signer, knows whether the cause was passing.#src(41)

#keyidea[Authorise the addresses you connect to, not the name you were given, and let each layer only take access away. A client's TLS identity is fixed when it starts; with a signer the key never enters the client, and a refusal is reported as the client's own.]

// ═════════════════════════════════════════════════════════════
= Recording and Playback
// ═════════════════════════════════════════════════════════════

#opening[Tests that call real HTTP services are slow, flaky and need credentials. The VCR tradition records real exchanges once and replays them afterwards. The idea is sound; the dangers are that a replay quietly stops matching reality, and that a recording quietly keeps a secret. HTTP Gun's playback and recording are built to make both dangers loud.]

== The VCR Lineage

Ruby's VCR set the pattern: record a test suite's HTTP interactions to *cassettes* on disk and replay them "for fast, deterministic, accurate tests", matching requests by method, URI, headers or body and filtering sensitive data.#src(32) VCR.py carried it to Python.#src(33) Its record modes show the family's central choice: by default a missing cassette is recorded and an existing one replayed; other modes record any unseen request, record everything, or only replay.#src(34)

Modes that record on a miss are convenient and risky: a test that drifts from its cassette can reach the network with whatever credentials the environment holds. HTTP Gun has no modes. A client is started for live use, for recording, or for playback, explicitly, and playback never falls back to the network.#src(36)

== Playback as an Ordered Cursor

A playback client answers from a script with one cursor in admission order. Each request is compared with the exchange at the cursor; a mismatch fails and consumes nothing, and a request after the last exchange fails as exhausted.#src(36) Order matters because the same request can deserve different answers over a test — the same GET before and after a POST — and a lookup that takes the first match anywhere in the file would lose that.#src(38)

A recorded test can still pass when it should fail. Code under test may treat a playback refusal as one more provider error and swallow it, so a stale cassette or a run that stopped early goes unnoticed; a downstream application found exactly that in its agent tests.#src(39) Only the playback session sees every request, so it keeps the record, and `testing.verify` reports the refused requests beside what was expected and the exchanges never used.#src(39)

#fig(fig-cursor(), caption: [Playback as a cursor. A mismatch fails the request and leaves the cursor in place; a match consumes the exchange. Verification returns a verdict listing refusals and leftovers; a test that asserts a clean verdict fails even when the code under test handled the error.])

#codefile("a verdict catches a swallowed mismatch")[
```rust
let _ = http_gun.send(client, stale_request)  // swallowed by the code
let assert Ok(testing.Verdict(mismatched: [_], unused: [_], ..)) =
  testing.verify(client)
```
]

== Recording Safely

A recording client reserves each exchange's position before it runs, so the file's order is the order of requests, not of completion, and concurrent exchanges cannot interleave.#src(36) Data is staged privately and published by one atomic filesystem operation, a hard link that refuses to replace a file or a rename that replaces it, so a cassette is either complete or absent.#src(38) Atomic visibility is not durability: surviving power loss would need file and directory synchronisation, which the library does not promise.#src(38)

#fig(fig-recording(), caption: [Recording separates order from timing. Positions are reserved before requests run; assembly follows those positions in a private staging area, and one link or rename is the commit point.])

What a fixture keeps is decided by redaction. By default common credential headers are removed and credential-named fields in queries, forms and JSON bodies are replaced; a body that cannot be scanned is stored as unparsable rather than kept whole, so the scan fails closed.#src(35) Tests that normalise volatile values can keep only named request headers and rewrite request bodies without ever touching a recorded answer.#src(39) Redaction is not secret detection: anything not listed is stored, and cleaning a cassette later does not withdraw a secret already committed.#src(35, 39)

Cassettes are also meant to be reviewed. A text body containing newlines is stored as its lines, so a re-recorded answer diffs line by line, and joining the lines gives back the exact bytes.#src(40) Storing JSON bodies as parsed JSON was rejected, because parsing and writing back changes key order, number spelling and escapes, and streamed replies are not JSON at all; a replay must return the provider's bytes, not a reformatting of them.#src(40)

#keyidea[Playback is offline and ordered, and a test can ask it what was refused and left unused. Recording reserves order before it runs, publishes in one atomic step, and stores bodies in a form a person can read and a replay can trust byte for byte.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: The Exchange as a Unit of Ownership]
// ═════════════════════════════════════════════════════════════

#opening[Outbound HTTP shows up everywhere a service depends on another: payment providers, identity providers, webhooks, model APIs streaming tokens. A typical BEAM application runs one shared, supervised client, hands narrowed views of it to each library and tenant, and routes the client's lifecycle events to its own telemetry.#src(35, 36) What goes wrong in production is the same everywhere: unbounded waits, retry storms, memory that grows with a slow reader, requests steered to internal addresses, secrets in fixtures.]

HTTP Gun answers each with one idea: an outbound call is an *exchange*, a resource with an owner, a lifetime, a permitted destination and an account of how far it got.

*Ownership.* One process owns each response and one reads it; bytes are pulled into a bounded queue, never pushed into a mailbox.

*Time.* Every call has a finite deadline that the waiting process enforces, with a disposable reply address; no lower layer's timer ends a call early.

*Evidence.* The client never retries. It reports whether a request could have left, including the one case where the wire proves it did not, and leaves retry policy to the code that knows what the request means.

*Authority.* Destinations are authorised by the addresses a connection uses, checked once and kept for that connection; views only narrow. A client's identity is fixed, and with a signer its key never enters the client.

*Fixtures.* Playback is offline and ordered and can testify against the code under test; recordings publish atomically and replay byte for byte.

These guarantees are the ground for the libraries built on HTTP Gun in the gleam-dream ecosystem — LLM Wire, Relay, Hellhound and Fabric — which translate its results into their own vocabularies while provider semantics and application retry stay out of the transport.#src(47)

#pullquote[A client cannot know what a request means. It can know who owns it, how long it may take, where it went, and whether it left.]

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–34 are specifications, official documentation and engineering writing. Entries 35–47 are HTTP Gun's README, design and the decision records behind the ideas this booklet explains, and the ecosystem design that composes it.
]

#let works = (
  ("RFC 9110: HTTP Semantics", "IETF", "https://www.rfc-editor.org/rfc/rfc9110.html"),
  ("RFC 9112: HTTP/1.1", "IETF", "https://www.rfc-editor.org/rfc/rfc9112.html"),
  ("RFC 9113: HTTP/2", "IETF", "https://www.rfc-editor.org/rfc/rfc9113.html"),
  ("RFC 9114: HTTP/3", "IETF", "https://www.rfc-editor.org/rfc/rfc9114.html"),
  ("RFC 6066: TLS Extensions — Server Name Indication", "IETF", "https://www.rfc-editor.org/rfc/rfc6066.html"),
  ("RFC 8446: The Transport Layer Security (TLS) Protocol Version 1.3", "IETF", "https://www.rfc-editor.org/rfc/rfc8446.html"),
  ("RFC 1918: Address Allocation for Private Internets", "IETF", "https://www.rfc-editor.org/rfc/rfc1918.html"),
  ("RFC 6890: Special-Purpose IP Address Registries", "IETF", "https://www.rfc-editor.org/rfc/rfc6890.html"),
  ("gun — function reference (Gun 2.6)", "Nine Nines", "https://ninenines.eu/docs/en/gun/2.6/manual/gun/"),
  ("Gun User Guide — Connection (Gun 2.6)", "Nine Nines", "https://ninenines.eu/docs/en/gun/2.6/guide/connect/"),
  ("Gun User Guide — Introduction (Gun 2.6)", "Nine Nines", "https://ninenines.eu/docs/en/gun/2.6/guide/introduction/"),
  ("Processes — Process Aliases", "Erlang Reference Manual", "https://www.erlang.org/doc/system/ref_man_processes.html"),
  ("My OTP 24 Highlights — EEP 53: process aliases", "Erlang/OTP blog", "https://www.erlang.org/blog/My-OTP-24-Highlights/"),
  ("ssl — key option with sign_fun", "Erlang/OTP", "https://www.erlang.org/doc/apps/ssl/ssl.html"),
  ("net/http — Client.Timeout, Transport", "Go standard library", "https://pkg.go.dev/net/http"),
  ("context", "Go standard library", "https://pkg.go.dev/context"),
  ("Deadlines", "gRPC documentation", "https://grpc.io/docs/guides/deadlines/"),
  ("Addressing Cascading Failures", "Google, Site Reliability Engineering", "https://sre.google/sre-book/addressing-cascading-failures/"),
  ("Timeouts, retries and backoff with jitter (Marc Brooker)", "Amazon Builders' Library", "https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter"),
  ("Mint.HTTP", "HexDocs (Mint)", "https://mint.hexdocs.pm/Mint.HTTP.html"),
  ("Finch", "HexDocs (Finch)", "https://finch.hexdocs.pm/Finch.html"),
  ("Req.Steps — retry", "HexDocs (Req)", "https://req.hexdocs.pm/Req.Steps.html"),
  ("reqwest::ClientBuilder", "docs.rs", "https://docs.rs/reqwest/latest/reqwest/struct.ClientBuilder.html"),
  ("OkHttpClient.kt (source)", "square/okhttp on GitHub", "https://github.com/square/okhttp/blob/master/okhttp/src/commonJvmAndroid/kotlin/okhttp3/OkHttpClient.kt"),
  ("Client — API reference", "nodejs/undici on GitHub", "https://github.com/nodejs/undici/blob/main/docs/docs/api/Client.md"),
  ("Reactive Streams", "reactive-streams.org", "https://www.reactive-streams.org/"),
  ("Server Side Request Forgery Prevention Cheat Sheet", "OWASP", "https://cheatsheetseries.owasp.org/cheatsheets/Server_Side_Request_Forgery_Prevention_Cheat_Sheet.html"),
  ("Access instance metadata for an EC2 instance", "AWS documentation", "https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instancedata-data-retrieval.html"),
  ("Get instance properties by using the metadata service", "Alibaba Cloud documentation", "https://www.alibabacloud.com/help/en/ecs/user-guide/view-instance-metadata/"),
  ("The Idempotency-Key HTTP Header Field (draft 09)", "IETF httpapi WG", "https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/"),
  ("Idempotent requests", "Stripe API reference", "https://docs.stripe.com/api/idempotent_requests"),
  ("VCR", "vcr/vcr on GitHub", "https://github.com/vcr/vcr"),
  ("VCR.py", "VCR.py documentation", "https://vcrpy.readthedocs.io/en/latest/"),
  ("VCR.py — Usage: record modes", "VCR.py documentation", "https://vcrpy.readthedocs.io/en/latest/usage.html"),
  ("HTTP Gun README", "gleam-dream/http_gun", "https://github.com/gleam-dream/http_gun/blob/main/README.md"),
  ("HTTP Gun design", "gleam-dream/http_gun", "https://github.com/gleam-dream/http_gun/blob/main/docs/design/design.typ"),
  ("Checked addresses and narrowing views", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0004-checked-addresses-and-narrowing-views.md"),
  ("One cassette schema and atomic publication", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0005-one-cassette-schema-and-atomic-publication.md"),
  ("Verify playback and narrow masking", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0018-verify-playback-and-narrow-masking-for-record-replay-consumers.md"),
  ("Store cassettes as readable lines", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0019-store-cassettes-as-readable-lines-in-schema-3.md"),
  ("Sign client certificates through an application signer", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0020-sign-client-certificates-through-an-application-signer.md"),
  ("Every call carries a deadline its caller enforces", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0021-every-call-carries-a-deadline-its-caller-enforces.md"),
  ("Prepare one connection per waiting request", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0022-prepare-one-connection-per-waiting-request.md"),
  ("Report a refusal on a closing connection as not sent", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0023-report-a-refusal-on-a-closing-connection-as-not-sent.md"),
  ("Only the caller's deadline ends a call", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0024-only-the-caller-deadline-ends-a-call.md"),
  ("A read the reader gave up loses no chunk", "gleam-dream/http_gun ADR", "https://github.com/gleam-dream/http_gun/blob/main/docs/adr/0025-a-read-the-reader-gave-up-loses-no-chunk.md"),
  ("Ecosystem design: libraries and their boundaries", "gleam-dream/oversight", "https://github.com/gleam-dream/oversight/blob/main/docs/design/design.typ"),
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
