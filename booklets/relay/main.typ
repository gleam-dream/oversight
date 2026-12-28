#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Carrying Context: The Model Context Protocol and Typed Tool Exchanges",
  short-title: "Carrying Context")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 24mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("MCP · JSON-RPC · Gleam on the BEAM", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Carrying\ Context]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      The Model Context Protocol, and the\ ideas behind Relay's typed exchanges]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Messages · Primitives · Transports · Ownership · Evidence · Authority", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on agent protocols", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Carrying Context]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      The Model Context Protocol, and how Relay\ serves and calls typed tools]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam, typeset with Erlang syntax highlighting. They match Relay 0.3.1.])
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
= Why Agents Need a Protocol
// ═════════════════════════════════════════════════════════════

#opening[A language model on its own knows only what it was trained on and what is in front of it. To read a ticket, query a database or open a file, it needs a program that does those things and reports back. The Model Context Protocol (MCP) is an agreement about how such programs talk to the applications that host models. This chapter sets out the problem MCP solves, the protocols it descends from, and the place of Relay, the Gleam library this booklet accompanies.]

== The integration problem

Before MCP, every pairing of an AI application with a data source was its own piece of work. Anthropic's announcement of the protocol, on 25 November 2024, put it plainly: every new data source required its own custom implementation, which made connected systems hard to scale#src(1). An application that wanted files, tickets and a database wrote three adapters; a second application wrote three more. The count grows with the product of applications and sources, and every adapter is a private contract.

A shared protocol turns that product into a sum: each application implements the client side once, each source implements the server side once, and any client can talk to any server.

#fig(fig-nxm(), caption: [The arithmetic of a shared protocol. Point-to-point adapters grow with the product of applications and sources; one protocol needs one client per application and one server per source.])

The first release shipped a specification, SDKs, local server support in the Claude desktop applications and open-source servers for systems such as GitHub, Slack and Postgres#src(1). In December 2025 Anthropic donated MCP to the Agentic AI Foundation, a fund of the Linux Foundation; its maintainers and public proposal process still decide its direction#src(2).

== Two ancestors

MCP borrows its message format from JSON-RPC 2.0, a small remote-procedure-call convention from 2010 that defines requests, responses, errors and notifications and little else#src(3). It borrows its architecture from the Language Server Protocol (LSP), which Microsoft announced in June 2016 so that a language's tooling could be written once and used by many editors#src(4). A language server runs as a separate process and talks to the editor over JSON-RPC#src(5). The MCP specification names the debt directly: it "takes some inspiration from the Language Server Protocol"#src(6). Like an editor launching a language server, an MCP host can launch a server as a child process; and until 2026 every MCP connection began, as an LSP connection does, with an `initialize` handshake that exchanged capabilities#src(7).

#fig(fig-lineage(), caption: [From a message convention to an agent protocol. MCP's revisions are named by date; Relay implements the newest, `2026-07-28`.])

MCP revises itself in dated versions. `2025-03-26` introduced the Streamable HTTP transport and an OAuth-based authorization framework#src(8)\; `2025-06-18` added structured tool output and recast servers as OAuth resource servers#src(9)\; `2026-07-28` made the protocol stateless, replaced server-initiated requests with multi round-trip requests, and replaced the server's notification stream with an explicit subscription request#src(10).

== Hosts, clients, servers and primitives

A _host_ is the LLM application; it runs one _client_ per connection; a _server_ offers context and capabilities#src(6). Servers offer three kinds of primitive, each controlled by a different party. _Tools_ are model-controlled functions the model may invoke#src(11). _Resources_ are data identified by URIs, which the application chooses to bring into context#src(12). _Prompts_ are templates the user picks, for example as slash commands#src(13). A completion utility suggests values for prompt and resource arguments as the user types.

#fig(fig-architecture(), caption: [The roles of MCP. A host runs one client per server; each server offers primitives that different parties control.])

The specification is candid that it cannot enforce safety: tools are arbitrary code execution, descriptions of tool behaviour are untrusted unless they come from a trusted server, and hosts must get the user's consent before invoking a tool#src(6).

== Where Relay stands

Relay is a Gleam library for the Erlang VM that provides both an MCP server and an MCP client, over stdio and Streamable HTTP, for revision `2026-07-28` only#src(14). Its design gives its scope in one sentence: it carries MCP meaning and owns the lifetime of protocol work, while business effects, retry policy and identity providers belong to the application#src(15).

Two ideas set Relay apart, and they get the most space here. The first is the _typed tool contract_: one Gleam value describes a tool, and the same value declares it, binds the server's handler and types the client's call (Chapter 3). The second is _delivery evidence_: every failed call says whether the request was not sent, may have been sent, or completed its exchange, so the application can tell whether a retry could repeat an effect (Chapter 5). Around both runs a discipline of ownership: Relay decides where every answer goes and how long abandoned work may run.

#keyidea[MCP is JSON-RPC messages plus an LSP-style client–server model, aimed at AI hosts. Relay implements one revision of it and adds typed contracts that cross the wire and explicit evidence about delivery.]

// ═════════════════════════════════════════════════════════════
= Messages and Self-Contained Requests
// ═════════════════════════════════════════════════════════════

#opening[Every MCP interaction is a JSON-RPC message. This chapter describes the envelope, the single mechanism JSON-RPC has for matching answers to questions, and the change that defines MCP's newest revision: each request now carries everything a server needs to process it.]

== The envelope

A JSON-RPC request has a `method`, optional `params` and an `id`; a message without an `id` is a _notification_, and the receiver must not reply to it. A response echoes the `id` and carries exactly one of `result` or `error`. Errors have an integer code, and the specification reserves a few: −32700 for unparsable JSON, −32600 for an invalid request, −32601 for an unknown method, −32602 for invalid parameters, −32603 for internal errors#src(3).

MCP narrows the envelope. Ids are strings or integers, never null, and must not repeat while the earlier request is unanswered; every result carries a `resultType`, `complete` or `input_required`; and the revision reserves −32020 to −32099 for errors MCP itself defines, such as −32022 for an unsupported protocol version#src(16). A notification has no reply, so its sender can never learn whether it was understood#src(3): MCP uses notifications for progress reports, cancellation on stdio, and subscription events, and receivers must be ready for notifications about work they no longer have.

#fig(fig-envelope(), caption: [The four JSON-RPC shapes as MCP `2026-07-28` uses them. A request's `_meta` carries its protocol version and client capabilities; a response echoes the id and carries either a result, with its `resultType`, or an error; a notification has no id and gets no reply.], placement: none)

== Who an answer belongs to

The id is a label chosen by the client, valid only while its request is open. Two clients may both use id `1`; one client may reuse `1` once it has received the answer to its first request#src(16); and MCP's own retry pattern sends one logical operation under several ids#src(17). Cancelling or abandoning a request does not free its id, but a server cannot assume every client obeys that rule. A server that runs requests concurrently and routes answers by id has a race with a client that breaks it: if request A with id 7 is cancelled and request B arrives with id 7 before A's answer, A's late answer can be written as B's response, and nothing in the envelope reveals the mistake.

#fig(fig-id-alias(), caption: [Why a wire id cannot own execution. Routing by id lets a late completion answer a request that reused the id too early, which a conforming client never does; routing by an identity the server allocates keeps every answer with its own request even when a peer breaks the rule.])

Relay states the fix as an invariant: wire ids never own execution#src(15). Each inbound message gets a fresh, server-allocated _exchange_ that records where its answer may go, and each admitted piece of handler work gets its own identity. Once an exchange has answered, or been closed by cancellation, it swallows any later output, so a slow handler cannot answer a request that is no longer its own#src(15). The client's id is echoed and nothing more.

== From sessions to stateless requests

Until 2026, MCP connections opened with `initialize`, then a `notifications/initialized` message; over HTTP the server could mint a session, carried in an `Mcp-Session-Id` header and ended with an HTTP DELETE#src(18). A session is state, and state constrains deployment: a request can be served only by a process that knows its session, so load-balanced servers need sticky routing or a shared session store.

The `2026-07-28` revision removed the handshake and the sessions#src(10). MCP is now stateless: every request carries its protocol version and client capabilities in `_meta`, and a server must not rely on earlier requests on the same connection to know them#src(16). A server that does not speak the requested version answers −32022 with the versions it does, and the client retries#src(19). A `server/discover` request returns versions, capabilities and server information, but clients need not call it#src(19). State that really spans calls, such as a shopping cart, becomes an explicit handle that the model passes as an ordinary argument and the server authorizes on every call#src(11).

#fig(fig-eras(), caption: [Two eras of MCP. A legacy connection moves through a handshake before it can do work; a modern request carries its own version and capabilities, and the server judges it alone.])

Statelessness also helps intermediaries. Every HTTP request mirrors its protocol version, method and tool or resource name into headers (`MCP-Protocol-Version`, `Mcp-Method`, `Mcp-Name`), so gateways and load balancers can route without parsing JSON; the server must refuse any request whose headers disagree with its body, with HTTP 400 and −32020, because a gateway applying policy to the header while the server executes the body is exactly the confusion an attacker wants#src(18).

#keyidea[Statelessness moves the agreement from the connection into the message. Any replica that shares the keys protecting client-held state can serve any request, and state that must persist becomes an explicit, authorized handle.]

Relay implements only the modern revision. It keeps the legacy handshake as a separate strategy in its design rather than a mode of the same state machine, because grafting a session onto stateless requests would invent prerequisites the new revision deliberately removed; that strategy is designed but not built#src(15).

// ═════════════════════════════════════════════════════════════
= Tools, Typed Contracts and Input Rounds
// ═════════════════════════════════════════════════════════════

#opening[A tool is a function offered across a process boundary. Each side has its own types; between them is JSON described by JSON Schema. Every MCP library must decide where the truth about a tool's inputs and outputs lives, and how much of it survives the trip. This chapter compares the common answers, explains Relay's, its most distinctive idea, and ends with the way a tool asks for more input in a stateless protocol.]

== What a tool declares and returns

A tool has a name, an optional description, an `inputSchema` that must be a JSON Schema object, an optional `outputSchema` and optional behavioural annotations such as `readOnlyHint`#src(11). A call returns `content`, a list of text, image, audio and resource blocks, and may return `structuredContent`, a JSON value matching the output schema; a tool that returns structured content should also return it serialized as text, for clients that read only content#src(11).

The specification separates two kinds of failure. A _protocol error_, such as an unknown tool or a malformed request, is a JSON-RPC error. A _tool execution error_, such as a failed API call, a business-rule refusal or invalid input, is an ordinary result with `isError: true`, because its text is feedback a model can use to correct itself#src(11). Relay follows that line and adds one rule: an unknown tool, a hidden tool and a tool the caller may not call give the same error, so a client cannot probe for tools it is not allowed to see#src(15).

== Where the schema comes from

Writing a schema by hand duplicates the handler's parameter types in a second language, and the two drift. Most SDKs therefore derive the schema from the host language's types. The Go SDK's `AddTool` is generic over input and output types and generates both schemas from them#src(20)\; FastMCP builds them from a Python function's type hints and return annotation#src(21)\; the TypeScript SDK takes a schema object from a library such as Zod and validates every call against it#src(22).

All of these protect the server: its handler receives arguments of the right shape. The client side is another matter. A TypeScript client calls a tool by name with a plain arguments object, and `structuredContent` comes back typed as `unknown`, to be checked and narrowed by hand#src(22). The contract the server's types expressed stops at the wire.

== One definition, three uses

Relay makes the contract a value. A `tool.Definition(input, output)` holds a validated name, an input codec and an output codec; a codec, from the JSON Blueprint library, both decodes and encodes and carries the JSON Schema of what it accepts#src(23). From that one value Relay derives the declaration a client lists, binds the server's handler, and types the client's call.

#fig(fig-definition(), caption: [One `Definition` and its three uses. The declaration's schemas come from the codecs; the server decodes arguments and encodes results with them; the client encodes arguments and decodes results with the same codecs.])

#block(breakable: false)[#codefile("one definition, used by the server and the client (adapted from the README)")[
```erlang
pub fn greet() -> tool.Definition(String, String) {
  let input = {
    use <- codec.record
    use name <- codec.field(
      "name",
      codec.string(),
      get: fn(name) { name },
    )
    codec.build(name)
  }
  tool.define("greet", input, codec.string())
}

// server side
server.new([tool.handle(greet(), fn(name) { Ok("Hello, " <> name) })])

// client side: Ok(client.Succeeded("Hello, Ada", _))
client.call(peer, greet(), "Ada")
```
]]

When client and server share the module that defines `greet()`, the Gleam compiler checks both against one type: a handler whose parameter type differs from the input codec's, or a call with the wrong argument type, does not compile#src(14). Two details make this work. Definitions are _admitted_, not merely built: Relay checks the name and that the input schema has an object root, because MCP arguments are always objects. And binding erases types at the right moment: a server holds tools of many types in one list, but each handler is joined to its codecs before the types are erased, so neither the server nor its callers handle untyped values#src(23).

#keyidea[In Relay a tool's contract is a value, not a document. The schema a client lists and the decoders both sides run come from one definition, so the compiler checks both ends against it.]

The cost is the one every shared contract has: both programs must import the definition, which suits a team that writes both sides, or a server that publishes a client package. For peers it did not compile against, Relay's client can list declarations and call them with plain JSON, and returns the structured content exactly as received, keeping an absent value distinct from an explicit `null`#src(15).

Two limits are worth knowing. Relay admits tool input schemas only within JSON Blueprint's finite profile, and reports anything outside it rather than silently narrowing a schema it cannot honour#src(14). And it treats annotations as the specification says: a peer's `readOnlyHint` is a claim, which an application must decide to trust#src(11).

== Asking the user mid-call

Some tools cannot finish without help: a confirmation, a choice, a completion from the client's own model. Earlier MCP revisions let the server send a request back to the client in the middle of a call. A stateless protocol has no session to send it on, so `2026-07-28` replaced that with multi round-trip requests.

A server that needs more information _answers_ the original request with an `InputRequiredResult`. Its `inputRequests` map holds keyed requests such as `elicitation/create`, which asks the user to fill a form; its optional `requestState` is an opaque string. The client gathers the answers and retries the original request with a new id, the same arguments, `inputResponses` and the exact `requestState`#src(17). Tool calls, prompt retrieval and resource reads may answer this way, and a server must not request input methods the client did not declare#src(17).

#fig(fig-mrtr(), caption: [One tool call in two rounds. The first round ends with an input request and signed state; the client asks the user, then repeats the call with a new id, the answers and the state. No server process remembers the first round.])

The pattern keeps servers stateless: whatever the second round needs from the first travels in `requestState`, which the client returns unread. Any replica that holds the key protecting that state can finish the call.

== Client-held state must be signed

State that passes through the client is attacker-controlled input. The specification requires servers to protect its integrity, with an HMAC or authenticated encryption, whenever it influences authorization or business logic, and recommends binding into it the authenticated principal, a short expiry and a digest of the originating request; even then, state is not single-use unless the server enforces that#src(17). A message authentication code works because only the key holder can produce a valid tag: the server appends HMAC(key, payload) to what it hands out and recomputes it on return, so any edit makes the tags disagree.

The same idea secures pagination. A listing that has more items returns a `nextCursor`, which the client sends back to get the next page#src(11)\; in a stateless protocol the cursor is client-held state too. Relay signs both its cursors and its request state with an HMAC under a random server key, binding each to the listing or operation it belongs to, so a forged cursor or a state carried from one tool to another is refused#src(15). Each `server.new` makes its own key and Relay 0.3.1 offers no way to set one, so replicas are interchangeable only when they serve the same `Server` value; a server built separately refuses another's cursors and state#src(15). Its design is candid that the state does not yet bind the caller's principal; an application whose second round authorizes something should check the principal again on that round#src(15).

On the client, Relay returns `InputRequired` with an opaque continuation that remembers the client, the tool, the arguments and the state; the application answers each request and resumes. Because the continuation keeps its origin, answers cannot be redirected to another tool#src(15).

#antipattern(
  [Carrying decisions such as "confirmed: true" or "the user is an administrator" in the request state as plain JSON.],
  [The client returns the state, so any client can rewrite it and skip a confirmation or raise its own privileges. The specification names this risk explicitly#src(17).],
  [Sign the state, keep decisions in the answers the user gives, and recheck authority against the authenticated principal on every round.],
)

// ═════════════════════════════════════════════════════════════
= Transports and Deployment
// ═════════════════════════════════════════════════════════════

#opening[MCP messages need a channel, and the channel decides the trust boundary. The specification defines two: the standard streams of a child process and HTTP. This chapter describes both, the streaming format HTTP uses, the attack that makes local servers less private than they look, and the shapes deployments usually take.]

== Stdio: a child and its pipes

In the stdio transport the host launches the server as a subprocess. Messages are single JSON objects separated by newlines; the server may log to standard error but must write nothing to standard output that is not an MCP message; cancellation is a `notifications/cancelled` naming the request; and shutdown begins when the host closes the server's standard input#src(24). The trust boundary is the parent process, and authorization does not apply: stdio servers take credentials from their environment#src(25).

The rule about standard output is easy to break on a runtime built for interactive terminals. On the BEAM, the VM's own terminal reader wants standard input, and the default logger writes to standard output. A Relay stdio server therefore runs in a VM started with `-noinput`, which keeps the runtime from reading input itself, and moves logging to standard error#src(14). When Relay is the client, it launches the child directly, without a shell, and passes only an allow-list of environment variables, so secrets in the host's environment do not leak into every tool it starts#src(14).

== Streamable HTTP and Server-Sent Events

Over HTTP, every client message is its own POST to one endpoint. The server answers either with one JSON object or with a Server-Sent Events stream scoped to that request, which can carry progress notifications before the final response; closing that stream is how the client cancels#src(18). Server-Sent Events, defined by the HTML standard, are lines of text: `data:` lines accumulate an event, a blank line dispatches it, and a line starting with a colon is a comment, which servers send every 15 seconds or so to keep idle proxies from closing the connection#src(26). Earlier revisions let clients resume a broken stream with `Last-Event-ID`; `2026-07-28` removed that, so a broken stream loses its request and the client must reissue it#src(10).

Long-lived change notifications, such as "the tool list changed", now come from an explicit `subscriptions/listen` request: the client names the kinds it wants, the server's first message acknowledges the subset it will honour, and every later notification carries the subscription's id#src(27). Relay acknowledges a subscription only after it is fully registered, so a client never holds an acknowledged stream that cannot deliver#src(15).

== DNS rebinding and the local server

A server on `localhost` looks private, but a web page can reach it. In a DNS rebinding attack, a page served from an attacker's domain arranges for that domain to resolve, moments later, to `127.0.0.1`; the browser sees one origin throughout and lets the page's script talk to the local port. The specification's defence is direct: validate the `Origin` header on every request and refuse invalid ones, bind only to localhost when running locally, and authenticate#src(18).

#fig(fig-rebinding(), caption: [DNS rebinding against a local MCP server. The attacker's name resolves first to the attacker and then to the loopback address; only the server's own checks of `Host` and `Origin` stop the request.])

Relay binds to the loopback address by default, checks `Host` and `Origin` against allow-lists before any application code runs, and refuses to listen on a public address without authentication unless the application explicitly opts out#src(14).

== Deployment shapes

Three shapes cover most deployments. A _local tool process_ is spawned by a desktop or IDE host over stdio and trusts its parent. A _remote endpoint_ sits behind TLS and often a gateway, is protected by OAuth, and runs as several stateless replicas, which `2026-07-28` makes straightforward as long as they share the key that signs client-held state. A _mounted endpoint_ lives inside an existing web application's router, sharing its login, tenants and data; Relay supports this by letting the application build a native context for each request, such as a tenant or principal, which every handler then receives#src(14).

#fig(fig-deployment(), caption: [Three common deployments. A local child trusts its parent; a remote endpoint scales as stateless replicas sharing one signing key behind a gateway and an authorization server; a mounted endpoint shares an application's routing and identity.], placement: none)

What goes wrong in production is mostly about boundaries: a stdio server that prints debug output and corrupts its own stream; a gateway that routes on headers the server never checks; an endpoint opened to the network without authentication; a long-running tool call killed by a proxy timeout while the work goes on. The next two chapters take up the last of these, and authorization.

// ═════════════════════════════════════════════════════════════
= Cancellation, Deadlines and Delivery Evidence
// ═════════════════════════════════════════════════════════════

#opening[A call can end in more ways than success or failure: the client gives up, a deadline passes, a connection drops with the request half-delivered. This chapter covers how MCP cancels and reports progress, how Relay bounds abandoned work, and Relay's second distinctive idea, a precise account of what the client knows about delivery.]

== Cancellation races completion

MCP's cancellation is advisory and racy by nature. On stdio the client sends `notifications/cancelled`; on HTTP it closes the request's stream. A cancellation may arrive after the work finished, and both sides must handle that; a server should stop work and send nothing more for the request#src(28). This differs from LSP, where a cancelled request still owes a response#src(7). Progress is opt-in: the client puts a `progressToken` in the request, and the server may send notifications whose `progress` value must increase each time#src(29).

Stopping publication is easy; stopping work is not. Relay separates the two. When a call is cancelled, its answer slot closes at once; the handler receives a cancellation signal it can select on, and a grace period, five seconds by default, to stop what it started elsewhere before it is killed#src(15). Relay's design states the limit plainly: killing a handler is neither compensation nor proof that a remote effect did not happen#src(15).

The same thinking sets Relay's HTTP deadline. Before a handler runs, a request may pass through application callbacks that can block, such as a token verifier or a context builder. Relay starts one deadline when it admits the request and makes those callbacks spend from it, so a hung verifier cannot hold a request forever and a late verdict can never start a tool#src(30).

== What the client knows

Every networked call has a moment after which the client cannot be sure the server did not act: the moment the request's first byte leaves. Before it, failure is clean; after it and before a valid reply, a timeout or a dropped connection leaves the outcome unknown. HTTP's response to the same problem is the Idempotency-Key header, an IETF draft that lets a client safely retry a POST that timed out by sending a key the server recognises#src(31).

#fig(fig-evidence(), caption: [Where each client failure lands. Everything before the request's first byte is `NotSent`; everything between that byte and a validated reply is `MaybeSent`; an HTTP status or JSON-RPC answer is `Completed`.])

Relay's client attaches this knowledge to every failure as _evidence_: `NotSent` means nothing reached the server and a retry cannot duplicate an effect; `MaybeSent` means the server may have acted; `Completed` means the server answered#src(32). Completion describes the exchange, not the effect: a tool that refused may have done half its work first#src(15). Relay never retries on its own; the decision belongs to the application, which alone knows whether an operation is idempotent#src(14).

#block(breakable: false)[#codefile("deciding a retry from the evidence (sketch)")[
```erlang
case client.call(peer, charge(), order) {
  Ok(result) -> handle(result)
  Error(error) ->
    case client.evidence(error) {
      client.NotSent -> retry(order)
      client.MaybeSent -> reconcile(order)
      client.Completed -> report(client.describe_error(error))
    }
}
```
]]

#keyidea[The client knows only what it saw on the wire. `NotSent`, `MaybeSent` and `Completed` report exactly that, and nothing in Relay turns `MaybeSent` into a guess.]

For operations that are not naturally idempotent, Relay carries an optional idempotency key from client to handler. It is unauthenticated input, so the application must key its records by the authenticated principal and the key together#src(15). A remote `idempotentHint` is no substitute: it is the peer's claim, and the specification tells clients not to trust annotations from untrusted servers#src(11).

#antipattern(
  [Wrapping every tool call in a generic retry loop that retries on any error or timeout.],
  [A timeout after the request was written is `MaybeSent`: the tool may have charged a card or sent an email, and a retry repeats it. A tool refusal is `Completed`, and retrying repeats a decision already made.],
  [Retry `NotSent` freely within the time budget. For `MaybeSent`, retry only operations idempotent by your own contract, send an idempotency key the handler records, or query the effect before deciding.],
)

// ═════════════════════════════════════════════════════════════
= Verify, Admit, Decide
// ═════════════════════════════════════════════════════════════

#opening[A remote MCP server that does anything worth protecting must know who is calling and for what. MCP adopts OAuth, with the server as a resource server that accepts bearer tokens. This chapter describes the pieces MCP selects, the PKCE flow clients use to obtain tokens, and how Relay divides the server's work between itself and the application.]

== MCP as an OAuth resource server

The authorization specification builds on OAuth 2.1 and a handful of RFCs, and applies to HTTP transports only#src(25). Discovery starts with a refusal. A request without a token gets HTTP 401 with a `WWW-Authenticate: Bearer` challenge whose `resource_metadata` parameter points at the server's protected resource metadata#src(25). That document, defined by RFC 9728, lives under `/.well-known/oauth-protected-resource` and names the resource and its authorization servers; a client must reject metadata whose `resource` differs from the server it asked, so one server cannot publish metadata for another#src(33). The client then reads the authorization server's own metadata, defined by RFC 8414#src(34), and runs an authorization-code flow.

#fig(fig-oauth(), caption: [MCP's authorization discovery, from refusal to an admitted request. The client learns where to authenticate from the server's own challenge and metadata.])

The flow uses Proof Key for Code Exchange (PKCE), defined in 2015 by RFC 7636 and required by OAuth 2.1#src(35, 36). For each authorization request the client invents a random secret, the _code verifier_, and sends only its base64url-encoded SHA-256 hash, the _code challenge_. The authorization server stores the challenge with the authorization code it issues. When the client redeems the code, it presents the verifier itself; the server hashes it and compares. An attacker who intercepts the code during the redirect cannot redeem it without the verifier, which never left the client#src(35).

Two rules then bind each token to one server. Clients must send RFC 8707's `resource` parameter, the server's URI, when asking for a token, so the authorization server can restrict the token's audience#src(37, 25). And servers must accept only tokens issued for them, never passing a token on to another service#src(25). Without the second rule, a malicious server that received a user's token could replay it against any server that trusts the same authorization server. RFC 6750 fixes the shape of refusals: no token, a bare challenge; a bad token, 401 `invalid_token`; too little privilege, 403 `insufficient_scope` naming the scope needed#src(38).

== Relay's split

Relay implements the server side and refuses to judge tokens itself. The application supplies a _verifier_ that checks signature, issuer and expiry, by whatever means it trusts, and returns an _attestation_: the principal, the token's audiences and its scopes. Relay then _admits_ the attestation: its audiences must be exactly the protected resource and nothing else, and every required scope must be present. The result, a _grant_, becomes the application's native context, and the application's tool policy decides which tools that caller may see and call#src(39).

#fig(fig-admission(), caption: [The path of a bearer token through a Relay endpoint, and who owns each step. Relay parses, admits and formats refusals; the application verifies, builds context and decides access.])

#block(breakable: false)[#codefile("a protected endpoint (adapted from Relay's examples)")[
```erlang
let verifier = {
  use token, _correlation <- authorization.verifier("jwt")
  validate(authorization.token_value(token))
  |> result.map(fn(c) {
    authorization.attestation(c, c.audiences, c.scopes)
  })
  |> result.replace_error(authorization.BearerRejected)
}
http.new_protected(service, verifier, protection, fn(_request, grant) {
  Ok(authorization.grant_principal(grant))
})
```
]]

The split keeps each decision with the party that can prove it. Cryptography and key rotation stay with a token library; resource and scope matching, which every MCP server needs and many get subtly wrong, live once in Relay; business permissions stay with the application. The audience comparison is deliberately exact, because a token valid for this server _and_ another is a token another server could replay here#src(39). And an unavailable verifier gets HTTP 503, not 401, because failing to check a token is not evidence that it is invalid#src(15). Relay does not yet implement the client side of OAuth; its design keeps that as planned work#src(14).

#antipattern(
  [Accepting any token the configured authorization server signed, without checking that its audience is this server.],
  [Every server that trusts that authorization server now accepts tokens minted for the others, so a token granted to a harmless server works against a powerful one. The specification forbids it#src(25).],
  [Have the verifier report the token's real audiences and compare them with this server's resource URI exactly, as Relay's admission does.],
)

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Contracts at Every Boundary]
// ═════════════════════════════════════════════════════════════

#opening[Each chapter of this booklet has looked at one boundary: between a client's label and a server's work, between a connection and a request, between a tool's types and the JSON on the wire, between one round of a call and the next, between a process and its pipes, between cancellation and cleanup, between what a client saw and what a server did, and between a token and a permission.]

MCP's newest revision has moved the protocol towards explicit boundaries. It removed sessions so that every request carries its own version and capabilities, replaced server-initiated requests with input rounds whose state travels with the client, and replaced an implicit notification stream with an acknowledged subscription#src(10). Each change turned connection-scoped state into an explicit part of a message.

Relay applies the same direction inside the library. It routes every answer to an identity it allocated, so reused ids cannot merge work. It makes a tool's contract a value that the compiler checks on both sides of the wire. It signs every piece of state it hands to clients. It bounds abandoned work in time and admits tokens only for exactly its own resource. And it says precisely what a client knows about delivery, leaving retries to the application that knows what an operation does.

For an engineer reading any MCP library, those boundaries make a checklist. Can a late completion answer a reused id? Does the client get typed results or `unknown`? Is client-held state signed? What happens when a verifier hangs? After a timeout, does the client know whether the request left? Are token audiences compared exactly? The answers decide how a system behaves when something fails.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Bracketed numbers in the text, such as #src(1), point to these works. Relay's own documents are linked at commit `9f50d7e`, the 0.3.1 release this booklet describes.
]

#let works = (
  ("Introducing the Model Context Protocol", "Anthropic, 25 November 2024", "https://www.anthropic.com/news/model-context-protocol"),
  ("MCP joins the Agentic AI Foundation", "MCP blog, 9 December 2025", "https://blog.modelcontextprotocol.io/posts/2025-12-09-mcp-joins-agentic-ai-foundation/"),
  ("JSON-RPC 2.0 Specification", "JSON-RPC Working Group", "https://www.jsonrpc.org/specification"),
  ("A Common Protocol for Languages", "VS Code blog, 27 June 2016", "https://code.visualstudio.com/blogs/2016/06/27/common-language-protocol"),
  ("Language Server Protocol overview", "Microsoft", "https://microsoft.github.io/language-server-protocol/overviews/lsp/overview/"),
  ("Specification, revision 2026-07-28", "Model Context Protocol", "https://modelcontextprotocol.io/specification/2026-07-28/"),
  ("Language Server Protocol Specification 3.17", "Microsoft", "https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/"),
  ("Key Changes, revision 2025-03-26", "Model Context Protocol", "https://modelcontextprotocol.io/specification/2025-03-26/changelog"),
  ("Key Changes, revision 2025-06-18", "Model Context Protocol", "https://modelcontextprotocol.io/specification/2025-06-18/changelog"),
  ("Key Changes, revision 2026-07-28", "Model Context Protocol", "https://modelcontextprotocol.io/specification/2026-07-28/changelog"),
  ("Tools", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/server/tools"),
  ("Resources", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/server/resources"),
  ("Prompts", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/server/prompts"),
  ("Relay README", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/README.md"),
  ("Relay design layer: typed MCP exchanges", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/docs/design/design.typ"),
  ("Base Protocol overview", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic"),
  ("Multi Round-Trip Requests", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/patterns/mrtr"),
  ("Transports: Streamable HTTP", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http"),
  ("Versioning and Compatibility", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/versioning"),
  ("Package mcp: AddTool", "Go SDK for MCP, pkg.go.dev", "https://pkg.go.dev/github.com/modelcontextprotocol/go-sdk/mcp"),
  ("Tools", "FastMCP documentation", "https://gofastmcp.com/servers/tools"),
  ("Calling tools", "MCP TypeScript SDK v2 documentation", "https://ts.sdk.modelcontextprotocol.io/v2/clients/calling.html"),
  ("Decision record: reuse native definitions and admit schemas explicitly", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/docs/adr/0002-reuse-definitions-and-finite-schema-admission.md"),
  ("Transports: stdio", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/stdio"),
  ("Authorization", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization"),
  ("HTML Living Standard: Server-sent events", "WHATWG", "https://html.spec.whatwg.org/multipage/server-sent-events.html"),
  ("Subscriptions", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/patterns/subscriptions"),
  ("Cancellation", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/patterns/cancellation"),
  ("Progress", "Model Context Protocol 2026-07-28", "https://modelcontextprotocol.io/specification/2026-07-28/basic/patterns/progress"),
  ("Decision record: own admission and execution under one deadline", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/docs/adr/0010-own-admission-and-execution-under-one-deadline.md"),
  ("The Idempotency-Key HTTP Header Field", "IETF HTTPAPI Working Group, Internet-Draft", "https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/"),
  ("Decision record: preserve delivery evidence and application composition", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/docs/adr/0005-preserve-evidence-and-application-composition.md"),
  ("RFC 9728: OAuth 2.0 Protected Resource Metadata", "IETF, April 2025", "https://datatracker.ietf.org/doc/html/rfc9728"),
  ("RFC 8414: OAuth 2.0 Authorization Server Metadata", "IETF, June 2018", "https://datatracker.ietf.org/doc/html/rfc8414"),
  ("RFC 7636: Proof Key for Code Exchange by OAuth Public Clients", "IETF, September 2015", "https://datatracker.ietf.org/doc/html/rfc7636"),
  ("The OAuth 2.1 Authorization Framework, draft 13", "IETF, 28 May 2025", "https://datatracker.ietf.org/doc/html/draft-ietf-oauth-v2-1-13"),
  ("RFC 8707: Resource Indicators for OAuth 2.0", "IETF, February 2020", "https://datatracker.ietf.org/doc/html/rfc8707"),
  ("RFC 6750: Bearer Token Usage", "IETF, October 2012", "https://datatracker.ietf.org/doc/html/rfc6750"),
  ("Decision record: separate verification, admission and tool policy", "gleam-dream/relay", "https://github.com/gleam-dream/relay/blob/9f50d7e9b0de95a8a54e66ce2ee8c2be5e34f0e6/docs/adr/0004-separate-verification-admission-and-policy.md"),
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
