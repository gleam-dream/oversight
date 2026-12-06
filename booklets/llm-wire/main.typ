#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "The Model Call: Wire Protocols, Streams and Typed Outcomes for Large Language Models",
  short-title: "The Model Call")

// ── Works, cited by key ──────────────────────────────────────
#let gh = "https://github.com/gleam-dream/llm_wire/blob/ae11d737870d9f20cf14e6041941c1e729c6489a/"
#let works = (
  ("vaswani", "Attention Is All You Need", "Vaswani et al., arXiv 2017", "https://arxiv.org/abs/1706.03762"),
  ("sennrich", "Neural Machine Translation of Rare Words with Subword Units", "Sennrich, Haddow, Birch, ACL 2016", "https://arxiv.org/abs/1508.07909"),
  ("tokens", "What are tokens and how to count them?", "OpenAI Help Center", "https://help.openai.com/en/articles/4936856-what-are-tokens-and-how-to-count-them"),
  ("anth-msgs", "Working with the Messages API", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/working-with-messages"),
  ("anth-context", "Context windows", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/context-windows"),
  ("anth-stop", "Handling stop reasons", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/handling-stop-reasons"),
  ("oai-state", "Conversation state", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/conversation-state"),
  ("g-inter", "Interactions API", "Google AI Studio documentation", "https://aistudio.google.com/docs/interactions"),
  ("anth-api", "Messages API reference", "Anthropic documentation", "https://platform.claude.com/docs/en/api/messages"),
  ("oai-chat", "Create chat completion", "OpenAI API reference", "https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create"),
  ("oai-agents", "New tools for building agents", "OpenAI, 11 March 2025", "https://openai.com/index/new-tools-for-building-agents/"),
  ("oai-resp", "Create a model response", "OpenAI API reference", "https://developers.openai.com/api/reference/resources/responses/methods/create"),
  ("g-text", "Text generation (generateContent)", "Google AI Studio documentation", "https://aistudio.google.com/docs/text-generation.md?generate-content=true"),
  ("g-index", "Documentation index (llms.txt)", "Google AI Studio", "https://aistudio.google.com/llms.txt"),
  ("litellm", "LiteLLM: Getting started", "LiteLLM documentation", "https://docs.litellm.ai/docs/"),
  ("dropparams", "Drop unsupported params", "LiteLLM documentation", "https://docs.litellm.ai/docs/completion/drop_params"),
  ("aisdk", "Providers and models", "AI SDK documentation", "https://ai-sdk.dev/docs/foundations/providers-and-models"),
  ("langchain", "Models", "LangChain documentation", "https://docs.langchain.com/oss/python/langchain/models"),
  ("spring", "Chat Client API", "Spring AI reference", "https://docs.spring.io/spring-ai/reference/api/chatclient.html"),
  ("reqllm", "ReqLLM", "agentjido/req_llm on GitHub", "https://github.com/agentjido/req_llm"),
  ("readme", "LLM Wire README", "gleam-dream/llm_wire", gh + "README.md"),
  ("design-gen", "LLM Wire design: Generation", "gleam-dream/llm_wire", gh + "docs/design/generation/design.typ"),
  ("whatwg", "HTML Living Standard: Server-sent events", "WHATWG", "https://html.spec.whatwg.org/multipage/server-sent-events.html"),
  ("w3c", "Server-Sent Events: history", "W3C", "https://www.w3.org/standards/history/eventsource"),
  ("anth-stream", "Streaming Messages", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/streaming"),
  ("anth-version", "Versions", "Anthropic API documentation", "https://platform.claude.com/docs/en/api/versioning"),
  ("oai-stream", "Responses streaming events", "OpenAI API reference", "https://developers.openai.com/api/reference/resources/responses/streaming-events"),
  ("g-api", "Generating content: API reference", "Google AI Studio documentation", "https://aistudio.google.com/api-reference/generate-content"),
  ("rfc9112", "RFC 9112: HTTP/1.1, §7.1 chunked coding, §9.3 persistence", "IETF", "https://www.rfc-editor.org/rfc/rfc9112.html"),
  ("rfc9113", "RFC 9113: HTTP/2, §5.4.2 and §6.4", "IETF", "https://www.rfc-editor.org/rfc/rfc9113.html"),
  ("adr-end", "Read a completed stream to the end of its body", "LLM Wire decision record", gh + "docs/adr/0019-read-a-completed-stream-to-the-end-of-its-body.md"),
  ("adr-unknown", "End an unrecognized stop reason with its own outcome", "LLM Wire decision record", gh + "docs/adr/0022-end-an-unrecognized-stop-reason-with-its-own-outcome.md"),
  ("react", "ReAct: Synergizing Reasoning and Acting in Language Models", "Yao et al., ICLR 2023", "https://arxiv.org/abs/2210.03629"),
  ("toolformer", "Toolformer: Language Models Can Teach Themselves to Use Tools", "Schick et al., arXiv 2023", "https://arxiv.org/abs/2302.04761"),
  ("oai-fc-2023", "Function calling and other API updates", "OpenAI, 13 June 2023", "https://openai.com/index/function-calling-and-other-api-updates/"),
  ("mcp-intro", "Introducing the Model Context Protocol", "Anthropic, 25 November 2024", "https://www.anthropic.com/news/model-context-protocol"),
  ("mcp-tools", "Model Context Protocol specification: Tools", "modelcontextprotocol.io", "https://modelcontextprotocol.io/specification/latest/server/tools"),
  ("anth-tools", "Handle tool calls", "Anthropic documentation", "https://platform.claude.com/docs/en/agents-and-tools/tool-use/handle-tool-calls"),
  ("anth-parallel", "Parallel tool use", "Anthropic documentation", "https://platform.claude.com/docs/en/agents-and-tools/tool-use/parallel-tool-use"),
  ("oai-fc", "Function calling", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/function-calling"),
  ("g-fc", "Function calling (generateContent)", "Google AI Studio documentation", "https://aistudio.google.com/docs/function-calling?generate-content=true"),
  ("aisdk-tools", "Tool calling", "AI SDK documentation", "https://ai-sdk.dev/docs/ai-sdk-core/tools-and-tool-calling"),
  ("adr-caller", "Keep conversations and durable execution with the caller", "LLM Wire decision record", gh + "docs/adr/0001-caller-owned-conversations.md"),
  ("willard", "Efficient Guided Generation for Large Language Models", "Willard and Louf, arXiv 2023", "https://arxiv.org/abs/2307.09702"),
  ("gbnf", "GBNF Guide", "ggml-org/llama.cpp on GitHub", "https://github.com/ggml-org/llama.cpp/blob/master/grammars/README.md"),
  ("oai-so-blog", "Introducing Structured Outputs in the API", "OpenAI, 6 August 2024", "https://openai.com/index/introducing-structured-outputs-in-the-api/"),
  ("oai-so", "Structured model outputs", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/structured-outputs"),
  ("anth-so", "Structured outputs", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/structured-outputs"),
  ("g-so", "Structured output (generateContent)", "Google AI Studio documentation", "https://aistudio.google.com/docs/structured-output?generate-content=true"),
  ("jsonschema", "JSON Schema: A Media Type for Describing JSON Documents (2020-12)", "json-schema.org", "https://json-schema.org/draft/2020-12/json-schema-core"),
  ("adr-optional", "Send files, optional answer fields and unstored responses", "LLM Wire decision record", gh + "docs/adr/0021-send-files-optional-answer-fields-and-unstored-responses.md"),
  ("cot", "Chain-of-Thought Prompting Elicits Reasoning in Large Language Models", "Wei et al., arXiv 2022", "https://arxiv.org/abs/2201.11903"),
  ("anth-think", "Building with extended thinking", "Anthropic documentation", "https://platform.claude.com/docs/en/build-with-claude/extended-thinking"),
  ("g-sigs", "Thought signatures (generateContent)", "Google AI Studio documentation", "https://aistudio.google.com/docs/thought-signatures.md?generate-content=true"),
  ("oai-reason", "Reasoning models", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/reasoning"),
  ("adr-replay", "Replay Anthropic thinking blocks in tool rounds", "LLM Wire decision record", gh + "docs/adr/0024-replay-anthropic-thinking-blocks-in-tool-rounds.md"),
  ("adr-thinking", "State a thinking level and count thought tokens", "LLM Wire decision record", gh + "docs/adr/0020-state-a-thinking-level-and-count-thought-tokens.md"),
  ("anth-errors", "Errors", "Anthropic API documentation", "https://platform.claude.com/docs/en/api/errors"),
  ("anth-rate", "Rate limits", "Anthropic API documentation", "https://platform.claude.com/docs/en/api/rate-limits"),
  ("oai-errors", "Error codes", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/error-codes"),
  ("oai-rate", "Rate limits", "OpenAI documentation", "https://developers.openai.com/api/docs/guides/rate-limits"),
  ("aip193", "AIP-193: Errors", "Google API Improvement Proposals", "https://google.aip.dev/193"),
  ("rfc6585", "RFC 6585: Additional HTTP Status Codes, §4", "IETF", "https://www.rfc-editor.org/rfc/rfc6585.html"),
  ("rfc9110", "RFC 9110: HTTP Semantics, §10.2.3 Retry-After", "IETF", "https://www.rfc-editor.org/rfc/rfc9110.html"),
  ("brooker", "Exponential Backoff And Jitter", "Marc Brooker, AWS Architecture Blog, 2015", "https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/"),
  ("idem", "The Idempotency-Key HTTP Header Field", "IETF httpapi working group draft", "https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/"),
  ("oai-py", "OpenAI Python library README", "openai/openai-python on GitHub", "https://raw.githubusercontent.com/openai/openai-python/main/README.md"),
  ("anth-py", "Python SDK", "Anthropic documentation", "https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/python"),
  ("design-root", "LLM Wire design: foundation and verification", "gleam-dream/llm_wire", gh + "docs/design/design.typ"),
  ("design-class", "LLM Wire design: Classification", "gleam-dream/llm_wire", gh + "docs/design/classification/design.typ"),
  ("adr-receipt", "Separate pure classification protocols from live settings", "LLM Wire decision record", gh + "docs/adr/0008-pure-classification-protocols.md"),
  ("guo", "On Calibration of Modern Neural Networks", "Guo, Pleiss, Sun, Weinberger, ICML 2017", "https://arxiv.org/abs/1706.04599"),
  ("g-audio", "Audio understanding", "Google AI Studio documentation", "https://aistudio.google.com/docs/audio"),
)
#let work-keys = works.map(w => w.at(0))
#let c(..ks) = src(..ks.pos().map(k => {
  let i = work-keys.position(x => x == k)
  assert(i != none, message: "unknown work: " + k)
  i + 1
}))

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 20mm, cover-art())
  #place(top + left, dx: 16mm, dy: 12mm,
    label-text("LLM Wire · Gleam · Erlang/OTP", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 158mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[The Model\ Call]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Wire protocols, streams and typed\ outcomes for large language models]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Tokens · Streams · Tools · Schemas · Replay · Failures", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A concept guide to provider protocols", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[The Model Call]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      What an LLM API call is, how providers differ,\ and what a typed client should promise]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam against LLM Wire 0.3.1, typeset with Rust syntax highlighting.])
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
= What a Model Call Is
// ═════════════════════════════════════════════════════════════

#opening[A call to a large language model looks like any other HTTP request: a JSON body goes out, and a JSON body, or a stream of small JSON events, comes back. Underneath, the provider turns the request into a sequence of tokens, runs a model that extends that sequence one token at a time, and stops for one of several reasons that it reports. The model keeps nothing between calls. Most of what a client library must get right follows from these three facts.]

== Tokens and Autoregressive Generation

Every current chat model descends from the Transformer, the attention-only architecture Vaswani and colleagues introduced in 2017#c("vaswani"). A Transformer reads integer *tokens* from a fixed vocabulary built by subword segmentation: frequent strings become one token, rare strings are spelled from smaller pieces. Byte-pair encoding, carried from data compression into machine translation by Sennrich, Haddow and Birch, is the best-known scheme#c("sennrich"). OpenAI's rule of thumb for English is about four characters, or three quarters of a word, per token#c("tokens"). Tokens are the unit in which providers bill, limit and count.

Generation is *autoregressive*. Given the tokens so far, the model assigns a probability to every token in the vocabulary; the provider samples one, appends it and repeats, each step conditioning on everything before it. Generation stops when the model emits an end-of-turn token, when the output reaches the caller's limit, when a stop sequence appears, or when the provider's own systems intervene, and the response names which as its *stop reason*#c("anth-stop").

#fig(fig-autoregress(), caption: [Generation one token at a time. The prompt and the generated tokens share one context window; at each step the model scores every candidate and the provider samples one. Sampling the end-of-turn token is what makes the stop reason a natural end.])

The *context window* bounds how many tokens one call can involve. Anthropic defines it as all the text the model can reference when it generates, the response included: system prompt, messages, tool definitions and output, thinking included#c("anth-context").

== The Call Is Stateless

The model remembers nothing. Anthropic states it directly: the Messages API is stateless and the caller sends the full conversation every time#c("anth-msgs"). A ten-turn conversation is ten calls, each carrying all the turns before it and paying for them again as input tokens. Providers have added server-side state to soften this. OpenAI's Responses API stores responses for 30 days by default and accepts a `previous_response_id` in place of the history, though the earlier tokens are still billed#c("oai-state")#(";") Google's Interactions API stores interactions by default#c("g-inter"). Stored state moves the conversation to two places, puts its retention in the provider's hands, and makes a request impossible to understand or replay from its own bytes.

LLM Wire, the Gleam library this booklet uses as its running example, takes the stateless model as its contract. The application owns the conversation, every request carries its own history, and the library never reads a stored response#c("readme", "adr-caller").

#keyidea[A model call is a function of the bytes sent, up to sampling. Whoever holds the conversation holds the state.]

== Three Dialects of One Conversation

Three request shapes dominate the commercial APIs: Anthropic's Messages, OpenAI's Chat Completions and its successor Responses, and Google's GenerateContent. They describe the same thing, a conversation in and a continuation out, and differ in nearly every field. Anthropic's Messages API takes a top-level `system` prompt, alternating user and assistant `messages` whose content is a list of typed blocks, and a required `max_tokens`#c("anth-api"). OpenAI's Chat Completions models role-tagged messages and answers tool calls in messages of role `tool`#c("oai-chat")#(";") its Responses API, introduced in March 2025, replaces messages with a list of *items*, function calls and their outputs among them#c("oai-agents", "oai-resp"). Google's GenerateContent sends `contents` of role `user` or `model` made of `parts`, with a separate `systemInstruction`#c("g-text"), and Google's documentation now presents its newer Interactions API as the default#c("g-index").

#fig(fig-dialects(), caption: [One conversation in three dialects: a system prompt, a question, a tool call and its result. The system prompt lives in three places, the assistant is `assistant`, an item, or `model`, and only OpenAI sends tool arguments as a string of JSON (red) rather than an object (green).])

== What a Neutral Library Does at the Edges

Every ecosystem now has a library that promises one interface over many providers. In Python, LiteLLM calls more than a hundred providers through OpenAI's format#c("litellm") and LangChain gives chat models a common interface with tool binding and structured output#c("langchain"). In JavaScript, Vercel's AI SDK hides provider differences behind a unified interface#c("aisdk"). On the JVM, Spring AI's `ChatClient` offers one fluent API with portable options#c("spring"). In Elixir, ReqLLM standardises requests and responses with a canonical data model built on Req#c("reqllm").

The promise holds for a prompt in and text out. It frays when a caller asks for something one provider cannot do. There are three answers. Leave the feature out of the common interface; translate where possible and drop the rest, as LiteLLM's `drop_params` setting does with parameters a provider does not support#c("dropparams")#(";") or refuse the request, naming what cannot be carried, before anything is sent.

#fig(fig-leaks(), caption: [Three answers to a feature one provider lacks. Leaving it out is safe and blind; dropping it lets the call succeed while the caller's intent disappears; refusing before effects turns the difference into a value the caller must handle.])

LLM Wire takes the third answer as a principle: unsupported requests are rejected before any effect, and a requested feature is never silently discarded#c("design-gen"). It splits every call in two. `prepare` validates and encodes a request for the chosen provider without opening a socket or starting anything; `run` or `stream` executes the prepared value through an HTTP client the application owns. Because preparation knows the provider, a schema it cannot compile, a file type it cannot read or a setting it has no field for fails there, named, with nothing sent#c("design-gen").

#codefile("prepare, then run: a plain call")[
```rust
let request = llm_wire.request("gpt-5", [llm_wire.user(text)])
case llm_wire.prepare(openai.new(api_key) |> openai.config, request) {
  Error(problem) -> Error(error.describe_prepare_error(problem))
  Ok(prepared) ->
    case llm_wire.run(client, prepared) {
      Ok(llm_wire.Answer(text:, ..)) -> Ok(text)
      Ok(_) -> Error("no final answer")
      Error(failure) -> Error(llm_wire.describe_failure(failure))
    }
}
```
]

The cost is visible: a caller who switches providers may meet preparation errors where a forgiving library would have succeeded. The benefit is that a successful call means what the caller asked for.

// ═════════════════════════════════════════════════════════════
= Streaming: Events, Fragments and Endings
// ═════════════════════════════════════════════════════════════

#opening[A model may take a minute to finish, and a person watching wants the first words at once. All three providers stream: the response stays open while the model generates and each increment travels as an event. The transport is a browser format from the mid-2000s; what travels inside it differs by provider and grows every few months.]

== Server-Sent Events

Server-sent events were proposed by Ian Hickson at the WHATWG around 2006, became a W3C Recommendation in February 2015, and now live in the HTML Living Standard#c("whatwg", "w3c"). A `text/event-stream` response carries UTF-8 lines ending in CRLF, LF or CR. A line `field: value` sets `event`, `data`, `id` or `retry`; several `data` lines join with newlines; a line starting with a colon is a comment, used as a keep-alive; a blank line dispatches the event; and an event left incomplete when the stream ends is discarded#c("whatwg").

The grammar is simple. Its delivery is not: the network hands over bytes in chunks whose boundaries mean nothing. A chunk can end inside a field name, between the CR and LF of one line ending, or inside a multi-byte character. A *framer* must keep the incomplete tail, resume where it stopped without rescanning, and bound how much it will hold, so that a provider that never sends a line end cannot exhaust memory. LLM Wire's framer does all three, with every line, event and buffer under a named limit#c("design-gen").

#fig(fig-sse-anatomy(), caption: [Framing across chunk boundaries. Chunk 1 ends inside a JSON string, so nothing is emitted; chunk 2 completes the first event, carries a comment and starts a field name that chunk 3 finishes. The output does not depend on where the boundaries fell.])

== Three Grammars Inside the Events

Anthropic's stream is explicitly structured: `message_start`, then for each content block a start, typed deltas and a stop, then `message_delta` with the stop reason and usage, and `message_stop`; `ping` events may appear anywhere, and an `error` event can arrive after the HTTP status was already 200#c("anth-stream"). OpenAI names every event `response.*`, from `response.created` through text and argument deltas to `response.completed`#c("oai-stream"). Gemini sends no named events at all: each `data:` line is a whole response object, and the last carries the finish reason and usage#c("g-api").

#fig(fig-provider-streams(), caption: [A short answer as three streams. Anthropic and OpenAI frame blocks with explicit open and close events; Gemini sends whole objects and ends with a finish reason. Only the navy events are progress a reader can show.])

The vocabularies grow. Anthropic tells clients to handle unknown event types gracefully and lists streaming event types among the enums its versioning policy may extend#c("anth-stream", "anth-version")#(";") OpenAI's reference already lists dozens of events beyond the core flow#c("oai-stream"). A client that fails on the first name it does not know will fail in production the week a provider ships a feature. LLM Wire applies one rule to everything it does not model: an unknown value is named by the provider's own string, never guessed, and never fatal on its own#c("adr-unknown"). An unknown event or block type is skipped and reported as progress, `UnrecognizedEvent`, and the call goes on; the chapter on outcomes shows the rule's second half, for stop reasons.

Inside the stream a reducer reassembles blocks. Several can be open at once, as when a model calls two tools whose argument fragments interleave, so each fragment is routed by the provider's own block key, and a fragment after a block closed, or a duplicate start, fails the stream rather than producing a quietly wrong turn#c("design-gen").

== When Is a Stream Over?

The library's most unusual streaming idea concerns the few bytes after the answer. A provider sends its terminal event before it ends the HTTP body, sometimes in the same chunk and sometimes in a later one#c("adr-end"). On HTTP/1.1, a chunked body ends with a zero-length last chunk, and a client must read the whole response to reuse the connection#c("rfc9112")#(";") on HTTP/2, cancelling one stream leaves the connection intact#c("rfc9113").

A client that closes the body the moment it sees the terminal event has its answer, but the HTTP exchange is cut short: an HTTP/1.1 connection cannot be reused, and a recording of the exchange, used later to replay it in tests, stores a complete answer with an aborted ending. Whether that happens depends only on how the provider split its last bytes. LLM Wire found it was the common case in its own recordings, not an edge#c("adr-end").

#fig(fig-read-to-end(), caption: [The end of a stream. Closing at the terminal event cuts the exchange off. Latching the outcome at the terminal, reading the rest of the body under a small bound, and only then delivering the outcome lets the exchange finish; a body that outlasts the bound is closed, and the outcome stands.])

The rule LLM Wire adopted: the outcome is decided at the terminal event and latched, nothing after it can change it, and the caller receives it only once the body has ended or a bound, one second and 64 KiB, has passed, so nothing the call started outlives it. Progress still arrives as it streams; only the final outcome waits. The cost is stated as plainly: every call pays the wait, and an outcome can arrive up to a second late from a server slow to end its body. Teaching the HTTP client to drain bodies on close was rejected, because only the protocol layer knows that the rest of a body carries no meaning; for any other early close, a close must stay a cancellation#c("adr-end").

#pullquote[Only the protocol layer knows that the rest of a body carries no meaning.]

Streams also need an owner. In LLM Wire a stream belongs to the process that started it: if that process exits, the call is cancelled and its connection released, and copied handles share one ending#c("design-gen"). Three timers bound how a stream can go wrong slowly: the whole call, the wait for the first token, which covers any silent reasoning, and the gap between events. Keep-alives and usage reports do not count as a first token, so a provider that pings while its model thinks is still waiting#c("design-gen").

// ═════════════════════════════════════════════════════════════
= Tool Use as a Protocol
// ═════════════════════════════════════════════════════════════

#opening[A model cannot look up the weather; it can only emit tokens. Tool use is the convention that lets tokens be a request: the application declares functions with schemas, the model answers with a call, the application runs it and sends the result back, and the model continues. Its hard questions are about authority: who decides that a call is complete, valid and allowed to run.]

== From Research to Wire Format

ReAct interleaved reasoning with actions in an external environment#c("react"), and Toolformer trained a model to decide for itself when to call simple APIs#c("toolformer"). OpenAI made the idea an API feature on 13 June 2023, with function descriptions in JSON Schema and the model choosing to emit a JSON object of arguments; the announcement already warned that tool output is untrusted input#c("oai-fc-2023"). In November 2024 Anthropic introduced the Model Context Protocol, which standardises how tool servers describe tools, each with a name, a description and an `inputSchema`#c("mcp-intro", "mcp-tools").

The three wire formats agree on the shape of a round. The response carries one or more complete calls, each with an identifier, and the calls are the common signal: Anthropic and OpenAI also stop with a reason meaning "tool use", while Gemini ends a round with calls with the same `STOP` as an answer, so each provider's termination is checked on its own terms. The next request replays the assistant turn and adds one result per call. Anthropic requires the results immediately after the calling turn and returns parallel calls by default#c("anth-tools", "anth-parallel")#(";") OpenAI may return several calls per turn#c("oai-fc")#(";") Gemini 3 returns a call identifier that must be echoed exactly#c("g-fc").

#fig(fig-tool-round(), caption: [One tool round with a caller-owned loop. The library returns the model's admitted calls and stops (4); deciding whether to run them, running them and building the next request (5–7) belong to the application. The second call carries the whole history again.])

== Who Owns the Loop

Most client libraries run the loop for the caller. Vercel's AI SDK executes tools and repeats the call until a stop condition such as a step count holds#c("aisdk-tools"). Running the loop inside the library is convenient and hides three decisions: whether a particular call is authorised, how many rounds a task may spend, and what to do with a tool's effect if the next model call fails.

LLM Wire returns the calls and stops. Its README calls it "a wire and execution library, not an agent framework"#c("readme"): the application, or an agent runtime above it, owns history, authorisation, execution, round budgets and retries#c("adr-caller").

#codefile("a tool round, owned by the caller")[
```rust
case llm_wire.run(client, prepared) {
  Ok(llm_wire.NeedsTools(turn:, ..)) if rounds > 0 -> {
    // authorize and run each call; answer it with llm_wire.tool_result
    let results = list.map(turn.calls, run_tool)
    let next =
      llm_wire.append(request, [message.Assistant(turn), ..results])
    answer_with_tools(client, config, next, rounds - 1)
  }
  Ok(llm_wire.Answer(text:, ..)) -> Ok(text)
  Ok(_) -> Error("no final answer")
  Error(failure) -> Error(llm_wire.describe_failure(failure))
}
```
]

== Fragments Are Not Calls

Arguments stream as fragments of JSON, to be accumulated and parsed only when the block ends#c("anth-stream", "oai-stream"). A fragment is the prefix of any value; it is not a call. LLM Wire states the invariant that incomplete arguments never become executable calls: fragments are display-only progress, and a tool request is returned only as a complete batch, each call parsed and validated against its declaration#c("design-gen"). An undeclared tool or invalid arguments fail the response, or, if the caller asks, are reported beside the batch so the application can answer them with an error and let the model correct itself. A response cut off by the output limit returns its partial calls only as evidence, never as a batch to dispatch.

#antipattern(
  [Executing tool calls as their argument fragments arrive, or running the partial calls of a response cut off by the output limit.],
  [A fragment can be the prefix of any value, and a cut-off call may lack required arguments or express an intent the model never finished. Executing it performs a real effect on evidence the model did not complete.],
  [Treat fragments as display only. Run only a complete, admitted batch, and decide each call under the application's own authorisation.],
)

// ═════════════════════════════════════════════════════════════
= Structured Output and Constrained Decoding
// ═════════════════════════════════════════════════════════════

#opening[An application extracting an invoice wants a value, not prose. For years the only tool was the prompt: ask for JSON, parse it, retry when it failed. Constrained decoding made invalid output impossible to sample, for the subset of JSON Schema each provider can compile. A typed client has to reconcile three things: the caller's own type, the schema each provider accepts, and the answer that comes back.]

== Masking the Next Token

Recall that the model scores every token and the provider samples one. *Constrained decoding* inserts a step between the two: a grammar compiled from the schema decides which tokens may legally come next, and every other token's probability is set to zero. Willard and Louf showed how to do this efficiently by treating generation as transitions of a finite-state machine and indexing the vocabulary against it, for regular expressions and context-free grammars; their implementation is the Outlines library#c("willard"). llama.cpp offers the same through GBNF grammars, converting a subset of JSON Schema to them#c("gbnf").

#fig(fig-logit-mask(), caption: [One step of constrained decoding. After `{"city": `, the grammar admits only the opening quote of a string. Every other token is masked before sampling, and the remaining probability is renormalised.])

OpenAI introduced Structured Outputs on 6 August 2024: the schema becomes a grammar, invalid tokens are masked, and on OpenAI's own evaluation of complex schemas the constrained model scored 100% against under 40% for an earlier model following instructions alone#c("oai-so-blog"). Anthropic and Google compile schemas to grammars or state machines as well#c("anth-so", "g-so"). The guarantee is about form only; Google's documentation says plainly that output matching the schema need not be semantically correct#c("g-so").

== Three Subsets of One Schema Language

JSON Schema 2020-12 is the shared language#c("jsonschema"), and no provider compiles all of it. OpenAI's strict mode requires an object root, every property listed as required, and no additional properties, and emulates an optional field as a union with `null`#c("oai-so"). Anthropic allows optional properties but not recursion or numeric constraints#c("anth-so"). Gemini admits ranges and ignores keywords it does not support#c("g-so"). A neutral library either projects the caller's type into each subset and refuses what does not fit, or quietly weakens the schema; LLM Wire projects and refuses#c("design-gen"). The projection only tells the provider what to generate. The caller's own codec still validates and decodes the answer, so a projection can never make the application accept a value its type does not allow.

== Optional Fields Through a Strict Provider

The strict subsets create one specific mismatch, and LLM Wire's answer to it is a small idea worth knowing. In the caller's type a field is optional: absent means "not known". OpenAI's strict mode has no absent fields, only required ones that may be `null`. So the library sends an optional field as required and nullable, and when the answer comes back it removes every `null` that sits where the caller's schema allows only absence, before validation, for every provider#c("adr-optional"). A `null` there can mean nothing else, and the caller's codec would refuse it. A field the caller declared nullable keeps its `null`.

#fig(fig-optional-projection(), caption: [An optional field through a strict provider. The schema sent makes the field required and nullable (2); the model writes `null` (3); the library removes it, because only absence can be meant (4); the answer text becomes the cleaned JSON (5), and the caller's unchanged codec reads the field as absent (6).])

Answers that fail anyway, malformed JSON, a schema violation or a value the codec rejects, are a typed failure that keeps the model's text and the reason, never a success with an error inside it#c("design-gen").

#keyidea[The schema sent to a provider is a projection; the caller's type is the contract. Constrained decoding narrows what the model can write, and the caller's codec still decides what the application accepts.]

// ═════════════════════════════════════════════════════════════
= Replay, Reasoning and the Token Budget
// ═════════════════════════════════════════════════════════════

#opening[Reasoning models think before they answer. Chain-of-thought prompting showed in 2022 that writing out intermediate steps improves answers to multi-step problems#c("cot")#(";") today's models do it themselves, often invisibly. The thinking is generated, billed and bounded like other output, and its sealed record must travel back with the conversation. Both facts break naive clients.]

== Sealed Reasoning Must Come Back Unchanged

Providers keep a model's reasoning secret but hand the client a sealed token of it, and check that token on the next turn. Anthropic's thinking blocks carry a `signature`, and `redacted_thinking` blocks are encrypted entirely; when tool results are returned, the turn's thinking blocks must come back complete and unmodified, or the request is rejected#c("anth-think"). Gemini's *thought signatures* must be returned exactly as received, and Gemini 3 rejects function calls without them#c("g-sigs").

To a client these tokens are opaque bytes with an order and a position that matter. LLM Wire keeps them as the turn's opaque replay data and sends them back in the order they arrived; the turn's text goes back as received, and each tool call is rebuilt from the call the application admitted, so the order of its JSON members can change#c("adr-replay"). It carries one idea further: a block of a type the library has never seen is treated as part of the turn, kept as the exact bytes it arrived in, and put back in its place. A library that parsed and re-serialised such a block would reorder its members or rewrite its numbers, and change bytes the provider may check#c("adr-replay").

#fig(fig-replay-blocks(), caption: [Replaying a reasoning turn. The provider's blocks go back in the same order. Thinking, sealed and unknown blocks and the text keep their bytes; a tool call is rebuilt from the admitted call. A turn rebuilt from its visible text and calls loses or moves the reasoning, and the provider rejects it.])

== One Limit for Thought and Text

On all three providers the output limit covers thinking and visible text together: OpenAI's limit includes reasoning tokens and can end a response with no visible output#c("oai-reason"), Anthropic counts thinking against `max_tokens`#c("anth-think"), and Google reports thought and visible counts separately#c("g-api"). In one production case a Gemini model given 1,024 output tokens thought for 979, wrote 41 and stopped with no text, while a count of visible tokens alone said 41#c("adr-thinking").

#fig(chart-budget(), caption: [Where the limit went. The model thought for 979 of its 1,024 tokens. Counting only visible tokens made the limit look barely touched; counting every generated token, with the thought count beside it, explains the empty answer.])

LLM Wire reports output as every generated token, the quantity the limit bounds, with the thought count beside it, and offers one *thinking level*, from minimal to maximal, written in each provider's own form: OpenAI's reasoning effort, Gemini's thinking level, Anthropic's adaptive-thinking effort#c("adr-thinking"). A level steers how the limit is spent and reserves nothing for visible text, so leave headroom; a level the provider cannot carry is refused in preparation.


// ═════════════════════════════════════════════════════════════
= Outcomes, Failures and Retries
// ═════════════════════════════════════════════════════════════

#opening[Every call ends in one of a handful of ways, and the type that names them is the most consequential interface a model client offers. It decides whether an application treats a cut-off answer as complete, a safety filter as a model's opinion, or a paid response as an error to retry. Three questions are worth keeping apart: how the response ended, how far the request got, and whether another attempt could help.]

== How a Response Ended

Providers report the ending as a stop reason. Anthropic documents seven, among them `pause_turn` for a server-side tool loop and `refusal`#c("anth-stop")#(";") Gemini's finish-reason enumeration has more than twenty, from `STOP` and `MAX_TOKENS` through `SAFETY` and `RECITATION` to `MALFORMED_FUNCTION_CALL`#c("g-api"). A typed client maps them onto a small set of outcomes, and the mapping is where meaning is decided. LLM Wire's outcomes are an answer, a tool request, an output-limited response with partial text, and a model's own refusal; a provider's safety filter is a failure of its own kind, because a filtered prompt is neither token exhaustion nor a considered refusal, and retrying it unchanged will not help#c("design-gen").

#fig(fig-outcomes(), caption: [From stop reason to outcome. Known reasons map to what they mean; a safety filter is a failure, distinct from a model's own refusal; a named provider fault fails; and a reason this version does not know ends the call with its own outcome.])

The interesting case is the reason no one has seen yet. Providers add stop reasons without notice. A client that fails the call on an unknown reason throws away a finished, paid answer, and a retry loop may pay for the same failure again; one that calls it an answer asserts a meaning it does not know. LLM Wire ends such a call with its own outcome, `UnrecognizedStop`, carrying the provider's reason unchanged and whatever text arrived before it, so the type system makes every application decide what an unknown reason means#c("adr-unknown").

== How Far the Request Got

A failure has a second dimension that matters for money and for effects. LLM Wire attaches *send evidence* to every failure: not sent, when nothing reached the network; maybe sent, when the provider may have received the request and spent tokens; or completed, when the provider finished a response, even an error#c("design-gen"). The guiding rule in its design is that unknown evidence stays unknown#c("design-root"). Absent token counts stay absent rather than zero, and closing a stream locally proves neither that the provider stopped nor that it rolled anything back.

== Retryable and Terminal

HTTP gives an error a status; providers add a code, and the two do not always agree. RFC 6585 defines 429 for rate limiting, optionally with a `Retry-After` header#c("rfc6585"), whose value is either seconds or an HTTP date#c("rfc9110"). OpenAI answers both a rate limit and an exhausted credit balance with 429, telling them apart only by code#c("oai-errors")#(";") Anthropic uses 529 for an overloaded service and a typed error envelope#c("anth-errors")#(";") Google's errors carry a canonical status string such as `RESOURCE_EXHAUSTED`#c("aip193"). Providers also report remaining capacity in rate-limit headers, and Anthropic describes its limits as a token bucket#c("anth-rate", "oai-rate"). A retry decision that reads only the status will wait out an empty account; one that parses the message text breaks on the next rewording. Reading the provider's own code, exactly and per provider, is the reliable middle.

The official provider SDKs retry connection errors, 408, 409, 429 and 5xx responses twice by default with exponential backoff#c("oai-py", "anth-py"). LLM Wire never retries. It returns *advice*: a prospect, may help, will not help unchanged, or unknown, and a delay, either the provider's own `Retry-After` or a signal to choose a backoff#c("design-gen").

#codefile("acting on retry advice")[
```rust
// import llm_wire.{Backoff, MayHelp, ProviderDelay, RetryAdvice}
case llm_wire.advise(failure) {
  RetryAdvice(MayHelp, delay: ProviderDelay(wait)) -> snooze(wait)
  RetryAdvice(MayHelp, delay: Backoff) -> retry_with_backoff()
  RetryAdvice(_, _) -> give_up(llm_wire.describe_failure(failure))
}
```
]

Keeping the provider's delay distinct from caller-chosen backoff lets a durable job queue treat the provider's wait as a snooze that spends no attempt. For backoff itself the standard advice is jitter, which spreads competing clients' retries and reduces total work#c("brooker"). "May help" is a prospect, not a safety guarantee: a maybe-sent failure may already have cost tokens or run a tool. HTTP's general answer to repeating non-idempotent requests is an idempotency key, now an IETF draft#c("idem")#(";") no generation API in this booklet offers one, which is one more reason the decision belongs to the application.

#fig(fig-retry-budget(), caption: [One budget for calls and waits. Two retries fit inside the deadline; the third provider delay does not, so the attempt ends with the original failure rather than retrying early or sleeping past the budget.])

#antipattern(
  [Retrying every failure automatically, a fixed number of times, after the provider's suggested delay.],
  [Some failures are terminal: an exhausted quota answered with 429, a safety filter, an invalid request. Others already cost tokens or ran a tool. An uncapped provider delay can exceed the caller's whole budget, and an attempt count alone does not bound total waiting.],
  [Read the prospect and the send evidence, cap the provider's delay against one deadline for calls and waits together, and give up with the original failure when the wait does not fit.],
)

// ═════════════════════════════════════════════════════════════
= Model Calls in Production
// ═════════════════════════════════════════════════════════════

#opening[The previous chapters followed one call. A deployed system makes thousands, inside an application with its own state, effects and failure handling. This chapter describes the usual architecture, the non-conversational uses of models that sit beside chat, and how such systems are tested without paying for every test.]

== A Typical Architecture

In a BEAM application the pieces sit in one supervision tree. A long-lived HTTP client is started and supervised by the application, which owns its pooling, trust and timeouts; the model-call library borrows it for each call and never starts or stops it#c("readme"). Above the library, an agent runtime runs the tool loop, approvals and round budgets, and stores the conversation; tool code performs effects only after authorisation; a durable job queue owns retries, mapping a provider's delay to a snooze; and observers receive lifecycle facts, never prompts, keys or answers#c("design-root", "design-gen").

#fig(fig-architecture(), caption: [A typical deployment. The library is a narrow layer between application state and three provider protocols. History, authorisation, effects, retries and the HTTP client each have an owner of their own.])

What goes wrong in production is mostly what the earlier chapters describe: answers cut by a limit that thinking consumed, retries that spend money on terminal errors, tool calls run on unfinished arguments, conversations rebuilt without their sealed reasoning, and streams cut off at the terminal event. Two more are operational. Request bodies and prompts are sensitive data, and logging them by default leaks them#c("readme"). And the protocols move under the application: Google's documentation now calls one of the three described here legacy#c("g-index").

== Beyond Chat: Classification and Transcription

Not every call is a conversation. A moderation queue asks whether a message is spam; a triage desk asks which team owns a ticket. A good classification answer is a distribution over the alternatives, not a label alone, and a confidence figure measures how concentrated that distribution is, not how likely it is to be right. Guo and colleagues showed in 2017 that modern neural networks are often poorly calibrated, their confidence systematically different from their accuracy#c("guo")#(";") LLM Wire's design accordingly names the provider's confidence "concentration evidence"#c("design-class").

The library adds one idea here: a *receipt* that rebuilds a decision without credentials. An application that must later explain why it routed a ticket stores the request and response it sent and received. Months later, after a restart and a key rotation, the same pure protocol definition and the same questions re-encode the expected request, compare it with the saved one, admit the saved answer again and rebuild the typed result, with no key and no network call; a changed question or a forged result fails as a typed error. This works because the protocol, which is fixed per version of the operation, is kept separate from live settings such as keys and endpoints, which change#c("adr-receipt"). Transcription, the third use, is a single bounded request: inline audio in, completed text out, never a partial transcript; Google's audio guide limits inline requests to 20 MB and counts audio at 32 tokens per second#c("g-audio").

== Testing Without a Provider

Evidence from live providers is slow, costs money and changes underneath. The usual answer is record and replay: capture real exchanges once, scrub them, and replay them offline. LLM Wire goes one step further with *semantic test replies*: a test describes what a provider sends, such as text, a tool call or a rate limit, and the library writes it in the selected provider's real wire format, so the test exercises the same stream reducer as production; a replay never falls back to the network#c("design-root"). The discipline pays for itself: a recording of real OpenAI tool rounds exposed an event the scripted replies had never sent, which had made every real OpenAI tool call fail#c("adr-optional").

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: A Call Is a Contract]
// ═════════════════════════════════════════════════════════════

#opening[A model extends a token sequence it does not remember. Three providers describe that sequence in three dialects. The answer arrives as fragments over a format older than the models; tools turn tokens into requests for effects; schemas turn them into values; sealed reasoning must travel back untouched; and the call ends for a reason that decides what it means. At each step there is a naive version that works on the happy path and fails somewhere expensive.]

The rules that survive are general. Keep the conversation with whoever owns the application's state. Refuse what cannot be translated before anything is sent. Treat fragments as progress and only completed batches as calls. Keep the caller's type as the contract and the provider's schema as a projection of it. Carry opaque provider data exactly. Represent the unknown as a value. And keep three questions about failure apart: how the response ended, how far the request got, and whether another attempt could help.

LLM Wire is one consistent answer to these rules on the BEAM, and it adds a few ideas of its own: a stream's outcome latched at the terminal event and delivered only when the exchange has ended, unknown stop reasons as an outcome the compiler forces callers to handle, optional fields reconciled with strict providers without touching the caller's type, unknown provider blocks carried byte for byte, and classification receipts that rebuild a decision without credentials. The field will keep moving, and the stance behind these ideas is the durable part: a model call is a contract between an application and a provider, and a library between them should make every clause visible.


// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Specifications, papers and documentation were read in November 2026; provider documentation changes often. LLM Wire's README, design documents and decision records are cited at commit `ae11d73`, the 0.3.1 release described.
]

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 7.8pt)
  for (i, (_, title, source, url)) in works.enumerate() {
    block(above: 0.55em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 5.6pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
