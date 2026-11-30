// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local vocabulary ─────────────────────────────────────────

// A token chip: a small rounded box holding mono text
#let chip(pos, w, body, state: "ok", h: 0.36, size: 4.8pt) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x, y - h / 2), (x + w, y + h / 2), radius: 0.05, fill: s.fill, stroke: stk(state, w: 0.5pt))
  content((x + w / 2, y), tm(body, size: size, fill: s.text))
}

// A numbered step marker, as in the model booklet
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.8pt, fill: paper))
}

// A card of monospace lines (plain Typst), for wire-format excerpts
#let card(body, fill: codebg, stroke: gold, width: auto) = box(width: width, inset: 5pt, radius: 3pt,
  fill: fill, stroke: 0.6pt + stroke, align(left, {
    set par(leading: 0.42em, justify: false, first-line-indent: 0pt)
    text(font: mono, size: 4.9pt, fill: ink, body)
  }))

#let hl(body, c: gold.darken(15%)) = text(fill: c, body)

// A labelled pill for state machines drawn with fletcher
#let st(name, sub, c, w: 62pt) = box(width: w, inset: (y: 5pt), radius: 12pt, fill: c.transparentize(85%), stroke: 0.8pt + c,
  align(center, { set par(leading: 0.4em, justify: false); tb(name, size: 6pt, fill: c.darken(10%)); if sub != none { linebreak(); ti(sub, size: 4.8pt) } }))
#let el(body, c: slate) = t(body, size: 4.9pt, fill: c)

// ═════════════════════════════════════════════════════════════
//  COVER ART — a stream of events becoming typed values
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  // falling stream of event lines
  for row in range(26) {
    let y = 118 - row * 4.4
    let x = 10
    for k in range(9) {
      seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
      let w = 3 + calc.rem(seed, 120) / 10
      if x + w > 142 { break }
      let fade = 40% + calc.rem(row, 5) * 9%
      let c = if calc.rem(seed, 7) == 0 { gold } else { rgb("#9fb6d4") }
      rect((x, y), (x + w, y + 1.3), radius: 0.6, fill: c.transparentize(fade), stroke: none)
      x = x + w + 2.2
    }
  }
  // the framer: a gold bar where bytes become events
  rect((6, 2), (146, 4.2), radius: 1.1, fill: gold, stroke: none)
  for (i, x) in (22, 52, 84, 116).enumerate() {
    circle((x, -8), radius: 2.2, fill: if i == 2 { heal.lighten(20%) } else { navy.lighten(45%) }, stroke: none)
    line((x, 1.8), (x, -5.6), stroke: 0.5pt + gold.lighten(20%))
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — What a model call is
// ═════════════════════════════════════════════════════════════

#let fig-autoregress() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let toks = (
    ("Be", "sup"), (" brief", "sup"), (".", "sup"),
    ("Capital", "ok"), (" of", "ok"), (" France", "ok"), ("?", "ok"),
    ("Paris", "heal"), (".", "heal"),
  )
  let x = 0.1
  let w = 0.86
  for (i, (tok, stv)) in toks.enumerate() {
    chip((x, 0.6), w, tok, state: stv)
    x = x + w + 0.06
  }
  // the next slot, being decided
  chip((x, 0.6), w, "⟨end⟩", state: "ghost")
  let xn = x
  x = x + w + 0.06
  // unused window
  rect((x, 0.42), (11.2, 0.78), radius: 0.05, fill: paper, stroke: (paint: mist.darken(25%), thickness: 0.5pt, dash: "dotted"))
  content(((x + 11.2) / 2, 0.6), ti("unused window", size: 4.8pt))
  // braces
  let brace(a, b, y, body, c) = {
    line((a, y), (b, y), stroke: 0.5pt + c)
    line((a, y), (a, y + 0.08), stroke: 0.5pt + c)
    line((b, y), (b, y + 0.08), stroke: 0.5pt + c)
    content(((a + b) / 2, y - 0.08), t(body, size: 4.8pt, fill: c), anchor: "north")
  }
  brace(0.1, 2.8, 0.28, "system prompt", gold.darken(10%))
  brace(2.86, 6.5, 0.28, "user message", navy)
  brace(6.56, 8.3, 0.28, "generated", heal)
  line((0.1, -0.35), (11.2, -0.35), stroke: 0.5pt + slate, mark: (start: "stealth", end: "stealth", fill: slate, scale: 0.4))
  content((5.65, -0.45), t("context window · prompt and output together must fit", size: 4.8pt, fill: slate), anchor: "north")
  // model and distribution
  rect((3.2, 2.0), (6.6, 2.7), radius: 0.1, fill: navy, stroke: none)
  content((4.9, 2.47), tb("model", size: 5.6pt, fill: paper))
  content((4.9, 2.2), t("reads every token before the next", size: 4.8pt, fill: paper))
  line((4.9, 0.85), (4.9, 1.95), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  let dist = (("⟨end⟩", 0.71), (" It", 0.14), (" The", 0.08), ("!", 0.04))
  for (i, (tok, p)) in dist.enumerate() {
    let y = 2.62 - i * 0.2
    content((7.55, y), tm(tok, size: 4.8pt), anchor: "east")
    rect((7.65, y - 0.07), (7.65 + p * 2.6, y + 0.07), fill: if i == 0 { heal } else { slate.lighten(35%) }, stroke: none)
    content((7.7 + p * 2.6, y), t(str(p), size: 4.8pt, fill: slate), anchor: "west")
  }
  line((6.62, 2.35), (7.0, 2.35), stroke: 0.5pt + slate)
  bezier((7.4, 1.82), (xn + w / 2, 0.82), (7.6, 1.2), (xn + w / 2, 1.3), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((10.1, 1.25), t("sample one token,", size: 4.8pt, fill: heal), anchor: "west")
  content((10.1, 1.05), t("append, repeat", size: 4.8pt, fill: heal), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — Three dialects
// ═════════════════════════════════════════════════════════════

#let fig-dialects() = {
  let head(name, sub) = align(center, { tb(name, size: 6pt, fill: navy); linebreak(); ti(sub, size: 4.8pt) })
  let w = 108pt
  grid(columns: (1fr, 1fr, 1fr), column-gutter: 5pt, row-gutter: 5pt,
    head("Anthropic Messages", "POST /v1/messages"),
    head("OpenAI Responses", "POST /v1/responses"),
    head("Google GenerateContent", "POST …:streamGenerateContent"),
    card(width: 100%)[
      #hl[system]: "Be brief.",\
      #hl[max_tokens]: 1024,\
      messages: [\
      #h(4pt){role: "user", content: [\
      #h(8pt){type: "text", …}]},\
      #h(4pt){role: "assistant", content: [\
      #h(8pt){type: "tool_use",\
      #h(10pt)id, name,\
      #h(10pt)input: #hl(c: heal)[{"city":"Paris"}]}]},\
      #h(4pt){role: "user", content: [\
      #h(8pt){type: "tool_result",\
      #h(10pt)tool_use_id, content}]}\
      ]
    ],
    card(width: 100%)[
      #hl[instructions]: "Be brief.",\
      max_output_tokens: 1024,\
      input: [\
      #h(4pt){role: "user", content: [\
      #h(8pt){type: "input_text", …}]},\
      #h(4pt){type: "function_call",\
      #h(8pt)call_id, name,\
      #h(8pt)arguments:\
      #h(10pt)#hl(c: crash)["{\\"city\\":\\"Paris\\"}"]},\
      #h(4pt){type:\
      #h(8pt)"function_call_output",\
      #h(8pt)call_id, output}\
      ]
    ],
    card(width: 100%)[
      #hl[systemInstruction]:\
      #h(4pt){parts: [{text: "…"}]},\
      generationConfig:\
      #h(4pt){maxOutputTokens: 1024},\
      contents: [\
      #h(4pt){role: "user", parts: [\
      #h(8pt){text: …}]},\
      #h(4pt){role: #hl[“model”], parts: [\
      #h(8pt){functionCall: {name, id,\
      #h(10pt)args: #hl(c: heal)[{"city":"Paris"}]}}]},\
      #h(4pt){role: "user", parts: [\
      #h(8pt){functionResponse:\
      #h(10pt){name, id, response}}]}\
      ]
    ],
  )
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Streaming
// ═════════════════════════════════════════════════════════════

#let fig-sse-anatomy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0, 3.95), tb("bytes as the transport delivers them", size: 5.4pt, fill: navy), anchor: "west")
  content((7.15, 3.95), tb("what the framer emits", size: 5.4pt, fill: heal), anchor: "west")
  let rows = (
    ("chunk 1", ("event: content_block_delta↵", "data: {\"delta\":{\"te"), (("nothing yet", "line incomplete: kept, not rescanned"),)),
    ("chunk 2", ("xt\":\"Bon\"}}↵↵", ": keep-alive↵", "event: content_bl"), (("event 1", "content_block_delta · Bon"), ("comment", "ignored"))),
    ("chunk 3", ("ock_stop↵", "data: {}↵↵"), (("event 2", "content_block_stop"),)),
  )
  for (i, (name, lines, outs)) in rows.enumerate() {
    let y = 3.3 - i * 1.2
    content((0, y + 0.08), tb(name, size: 4.8pt, fill: slate), anchor: "west")
    rect((0.95, y - 0.55), (6.6, y + 0.25), radius: 0.06, fill: codebg, stroke: 0.5pt + gold)
    for (k, l) in lines.enumerate() {
      content((1.05, y + 0.08 - k * 0.24), tm(l, size: 4.8pt, fill: ink), anchor: "west")
    }
    line((6.65, y - 0.15), (7.05, y - 0.15), stroke: 0.6pt + slate, mark: arrow-mark(slate))
    for (k, (a, b)) in outs.enumerate() {
      let yy = y + 0.05 - k * 0.42
      let c = if a == "nothing yet" { slate } else if a == "comment" { slate } else { heal }
      rect((7.1, yy - 0.17), (11.3, yy + 0.17), radius: 0.17, fill: if c == heal { heal-soft } else { mist.lighten(30%) }, stroke: 0.5pt + c)
      content((7.25, yy), tb(a, size: 4.8pt, fill: c), anchor: "west")
      content((8.25, yy), t(b, size: 4.8pt, fill: ink), anchor: "west")
    }
  }
  content((0.95, -0.35), ti("↵ is a line end (LF, CRLF or CR); a blank line dispatches; a line starting with “:” is a comment", size: 4.8pt), anchor: "west")
  content((0.95, -0.6), ti("each chunk here ends mid-line; a chunk can as well end between CR and LF, or inside a UTF-8 character", size: 4.8pt, fill: crash), anchor: "west")
})

#let fig-provider-streams() = {
  let pill(body, kind) = {
    let (f, s) = if kind == "delta" { (navy-soft, navy) } else if kind == "end" { (gold-soft, gold) } else if kind == "meta" { (paper, slate) } else { (heal-soft, heal) }
    box(width: 100%, inset: (x: 4pt, y: 3pt), radius: 6pt, fill: f, stroke: 0.5pt + s, tm(body, size: 4.8pt, fill: ink))
  }
  let col(title, items) = {
    align(center, tb(title, size: 6pt, fill: navy))
    v(2pt)
    for (body, kind) in items { pill(body, kind); v(-6pt) }
  }
  grid(columns: (1fr, 1fr, 1fr), column-gutter: 8pt,
    col("Anthropic", (
      ("message_start", "open"), ("content_block_start · text", "open"), ("ping", "meta"),
      ("content_block_delta · text_delta", "delta"), ("content_block_delta · text_delta", "delta"),
      ("content_block_stop", "open"), ("message_delta · stop_reason", "end"), ("message_stop", "end"))),
    col("OpenAI Responses", (
      ("response.created", "open"), ("response.in_progress", "meta"), ("response.output_item.added", "open"),
      ("response.output_text.delta", "delta"), ("response.output_text.delta", "delta"),
      ("response.output_item.done", "open"), ("response.completed", "end"))),
    col("Gemini", (
      ([data: {candidates: [{content:\ #h(8pt){parts: [{text}]}}]}], "delta"),
      ([data: {candidates: [… text …]}], "delta"),
      ([data: {candidates: [{\ #h(8pt)finishReason: "STOP"}],\ #h(4pt)usageMetadata}], "end"))),
  )
  legend(
    (box(width: 10pt, height: 6.5pt, radius: 3pt, fill: heal-soft, stroke: 0.5pt + heal), "structure"),
    (box(width: 10pt, height: 6.5pt, radius: 3pt, fill: navy-soft, stroke: 0.5pt + navy), "delta: semantic progress"),
    (box(width: 10pt, height: 6.5pt, radius: 3pt, fill: gold-soft, stroke: 0.5pt + gold), "terminal: stop reason, usage"),
    (box(width: 10pt, height: 6.5pt, radius: 3pt, fill: paper, stroke: 0.5pt + slate), "no progress (ping, unrecognized)"),
  )
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — The stream owner
// ═════════════════════════════════════════════════════════════

#let fig-read-to-end() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.2
  let row(y, title, c) = {
    content((x0, y + 0.45), tb(title, size: 5.4pt, fill: c), anchor: "west")
    line((x0, y), (2.7, y), stroke: 0.5pt + slate.lighten(30%))
  }
  let ev(x, y, c) = circle((x, y), radius: 0.07, fill: c, stroke: none)
  let term(x, y) = {
    line((x, y - 0.16), (x + 0.16, y), (x, y + 0.16), (x - 0.16, y), close: true, fill: gold, stroke: none)
  }
  // before
  let y1 = 2.6
  row(y1, "Close at the terminal event", crash)
  for x in (0.6, 1.0, 1.4, 1.8, 2.2) { ev(x, y1, navy) }
  term(2.8, y1)
  content((2.8, y1 - 0.22), t("message_stop", size: 4.8pt, fill: gold.darken(15%)), anchor: "north")
  line((3.1, y1), (4.6, y1), stroke: (paint: slate, thickness: 0.6pt, dash: "dashed"))
  content((4.05, y1 + 0.1), t("rest of body: never read", size: 4.8pt, fill: slate), anchor: "south")
  line((3.05, y1 - 0.22), (3.05, y1 + 0.22), stroke: 1pt + crash)
  content((4.8, y1), t("recorded aborted (cancelled) · HTTP/1.1 connection not reused", size: 4.8pt, fill: crash), anchor: "west")
  // after
  let y2 = 1.4
  row(y2, "Latch the outcome, read the rest of the body, then deliver", heal)
  for x in (0.6, 1.0, 1.4, 1.8, 2.2) { ev(x, y2, navy) }
  term(2.8, y2)
  content((2.8, y2 - 0.22), t("outcome latched", size: 4.8pt, fill: gold.darken(15%)), anchor: "north")
  rect((2.98, y2 - 0.1), (4.4, y2 + 0.1), radius: 0.1, fill: heal.transparentize(55%), stroke: none)
  content((3.7, y2 + 0.13), t("≤ 1 s · ≤ 64 KiB", size: 4.8pt, fill: heal), anchor: "south")
  line((4.45, y2 - 0.2), (4.45, y2 + 0.2), stroke: 1pt + heal)
  content((4.45, y2 - 0.22), t("end of body", size: 4.8pt, fill: heal), anchor: "north")
  line((4.55, y2), (5.0, y2), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((5.1, y2), t("outcome delivered · recorded finished · connection reused", size: 4.8pt, fill: heal), anchor: "west")
  // bound passes
  let y3 = 0.2
  row(y3, "The same rule when a body does not end in time", gold.darken(10%))
  for x in (0.6, 1.0, 1.4, 1.8, 2.2) { ev(x, y3, navy) }
  term(2.8, y3)
  rect((2.98, y3 - 0.1), (4.6, y3 + 0.1), radius: 0.1, fill: gold.transparentize(65%), stroke: none)
  content((3.8, y3 + 0.13), t("1 s passes, no end", size: 4.8pt, fill: gold.darken(15%)), anchor: "south")
  line((4.65, y3 - 0.2), (4.65, y3 + 0.2), stroke: 1pt + crash)
  content((4.85, y3), t("the worker closes the body · the latched outcome stands", size: 4.8pt, fill: ink), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Tool use
// ═════════════════════════════════════════════════════════════

#let fig-tool-round() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lanes = ((0.9, "Application", "history · policy", "ghost"), (4.0, "LLM Wire", "prepare · run", "ok"), (7.0, "Provider", "model", "sup"), (10.2, "Tool code", "your effect", "heal"))
  for (x, name, sub, stv) in lanes {
    let s = S(stv)
    rect((x - 0.8, 5.0), (x + 0.8, 5.55), radius: 0.08, fill: s.fill, stroke: 0.7pt + s.stroke)
    content((x, 5.37), tb(name, size: 5.2pt, fill: s.text))
    content((x, 5.15), t(sub, size: 4.8pt, fill: s.text))
    line((x, 5.0), (x, -0.25), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  }
  let msg(y, a, b, label, c, n, dashed: false) = {
    let st = if dashed { (paint: c, thickness: 0.7pt, dash: "dashed") } else { 0.7pt + c }
    line((a, y), (b, y), stroke: st, mark: arrow-mark(c))
    let mid = (a + b) / 2
    content((mid, y + 0.06), t(label, size: 4.8pt, fill: c), anchor: "south")
    step(n, (calc.min(a, b) + 0.25, y - 0.18))
  }
  msg(4.55, 0.9, 4.0, "prepare + run", navy, 1)
  msg(4.0, 4.0, 7.0, "POST: whole history", gold.darken(10%), 2)
  msg(3.45, 7.0, 4.0, "SSE: argument deltas, stop", navy, 3, dashed: true)
  msg(2.9, 4.0, 0.9, "NeedsTools(turn)", heal, 4, dashed: true)
  // application work
  rect((0.25, 1.95), (2.55, 2.55), radius: 0.06, fill: paper, stroke: 0.5pt + slate)
  content((1.4, 2.39), t("authorize · budget rounds", size: 4.8pt))
  content((1.4, 2.13), t("decode arguments", size: 4.8pt))
  msg(1.65, 0.9, 10.2, "execute the call (an effect only you own)", heal.darken(10%), 5)
  msg(1.15, 10.2, 0.9, "result under the call id", heal.darken(10%), 6, dashed: true)
  msg(0.6, 0.9, 4.0, "append, prepare, run", navy, 7)
  msg(0.05, 4.0, 7.0, "POST: history + turn + results", gold.darken(10%), 8)
  content((7.15, 0.05), ti("then Answer, or another round", size: 4.8pt), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Structured output
// ═════════════════════════════════════════════════════════════

#let fig-logit-mask() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0, 3.35), tm("{\"city\": ▌", size: 5.6pt), anchor: "west")
  content((1.9, 3.35), ti("the grammar's state here: a JSON string must start", size: 4.8pt), anchor: "west")
  let toks = (("\"", 0.30, true), ("Paris", 0.26, false), ("42", 0.18, false), ("}", 0.14, false), ("null", 0.12, false))
  let panel(x0, title, masked) = {
    content((x0, 2.85), tb(title, size: 5.2pt, fill: if masked { heal } else { navy }), anchor: "west")
    let total = toks.filter(((_, _, ok)) => ok).map(((_, p, _)) => p).sum()
    for (i, (tok, p, ok)) in toks.enumerate() {
      let y = 2.45 - i * 0.44
      content((x0 + 0.65, y), tm(tok, size: 5pt), anchor: "east")
      let shown = if masked { if ok { p / total } else { 0 } } else { p }
      let c = if masked { if ok { heal } else { crash } } else { navy }
      if shown > 0 {
        rect((x0 + 0.75, y - 0.12), (x0 + 0.75 + shown * 3.4, y + 0.12), fill: c.transparentize(25%), stroke: none)
        content((x0 + 0.82 + shown * 3.4, y), t(str(calc.round(shown, digits: 2)), size: 4.8pt, fill: slate), anchor: "west")
      } else {
        line((x0 + 0.75, y), (x0 + 1.4, y), stroke: (paint: crash, thickness: 0.6pt, dash: "dotted"))
        content((x0 + 1.5, y), t("masked: −∞", size: 4.8pt, fill: crash), anchor: "west")
      }
    }
  }
  panel(0, "model's distribution", false)
  line((5.25, 1.55), (5.85, 1.55), stroke: 0.7pt + gold, mark: arrow-mark(gold))
  content((5.55, 1.68), t("mask", size: 4.8pt, fill: gold.darken(10%)), anchor: "south")
  panel(6.0, "after the mask, renormalized", true)
})

#let fig-optional-projection() = {
  let sc(n, title, body, c: gold) = box(width: 100%, inset: 5pt, radius: 3pt, fill: c.transparentize(90%), stroke: 0.6pt + c, align(left, {
    set par(leading: 0.42em, justify: false, first-line-indent: 0pt)
    box(width: 9pt, height: 9pt, radius: 4.5pt, fill: gold, align(center + horizon, tb(str(n), size: 4.8pt, fill: paper)))
    h(3pt)
    tb(title, size: 5.2pt, fill: c.darken(25%))
    linebreak()
    text(font: mono, size: 4.9pt, fill: ink, body)
  }))
  let arrow = align(center + horizon, text(fill: gold, size: 9pt)[→])
  let back = align(center + horizon, text(fill: gold, size: 9pt)[←])
  grid(columns: (1fr, 8pt, 1fr, 8pt, 1fr), row-gutter: 6pt, align: horizon,
    sc(1, "the caller's codec", [name: string\ nickname: #hl[optional] string], c: navy), arrow,
    sc(2, "strict schema sent", [required: [name, nickname]\ nickname: anyOf [\ #h(6pt)#hl[{type: null}], {type: string}]]), arrow,
    sc(3, "the model answers", [{"name": "Ada",\ #h(3pt)"nickname": #hl(c: crash)[null]}], c: slate),
    [], [], [], [], align(center, text(fill: gold, size: 9pt)[↓]),
    sc(6, "decoded value", [Person(name: "Ada",\ #h(3pt)nickname: #hl(c: heal)[None])], c: heal), back,
    sc(5, "Answer.text", [{"name":"Ada"}\ #text(font: sans, size: 4.8pt, fill: slate)[the cleaned JSON, which\ the same codec decodes]], c: heal), back,
    sc(4, "cleaned before validation", [null where the field is optional\ and not nullable: removed\ → {"name": "Ada"}], c: heal),
  )
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Replay
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Thinking and the budget
// ═════════════════════════════════════════════════════════════

#let chart-budget() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 2.8
  let sx = 8.0 / 1024
  let bar(y, segs) = {
    let a = x0
    for (n, c, label) in segs {
      rect((a, y - 0.2), (a + n * sx, y + 0.2), fill: c, stroke: none)
      if label != none { content((a + n * sx / 2, y), t(label, size: 4.8pt, fill: paper)) }
      a = a + n * sx
    }
  }
  // limit line
  line((x0 + 1024 * sx, 0.3), (x0 + 1024 * sx, 2.85), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"))
  content((x0 + 1024 * sx, 2.9), tm("maxOutputTokens 1024", size: 4.8pt, fill: crash), anchor: "south-east")
  let y1 = 2.2
  content((x0 - 0.15, y1 + 0.08), tb("what Gemini spent"), anchor: "east")
  content((x0 - 0.15, y1 - 0.14), ti("MAX_TOKENS, no text", size: 4.8pt), anchor: "east")
  bar(y1, ((979, slate, "979 thought tokens"), (41, heal, none)))
  content((x0 + 1020 * sx - 0.05, y1 + 0.28), t("41 visible", size: 4.8pt, fill: heal), anchor: "south-east")
  let y2 = 1.4
  content((x0 - 0.15, y2 + 0.08), tb("visible count only"), anchor: "east")
  content((x0 - 0.15, y2 - 0.14), ti("thinking hidden", size: 4.8pt), anchor: "east")
  bar(y2, ((41, heal, none),))
  content((x0 + 41 * sx + 0.1, y2), tm("output: 41 · the limit looks barely touched", size: 4.8pt, fill: ink), anchor: "west")
  let y3 = 0.6
  content((x0 - 0.15, y3 + 0.08), tb("every generated token"), anchor: "east")
  content((x0 - 0.15, y3 - 0.14), ti("with the thought count", size: 4.8pt), anchor: "east")
  bar(y3, ((1020, navy.lighten(10%), "output: 1020 · of which thought: 979"),))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Outcomes and failures
// ═════════════════════════════════════════════════════════════

#let fig-outcomes() = {
  let reason(body) = box(width: 100%, inset: (x: 5pt, y: 4pt), radius: 3pt, fill: paper, stroke: 0.5pt + mist.darken(25%),
    align(left, { set par(leading: 0.42em, justify: false); body }))
  let out(name, sub, c, dash: false) = box(width: 100%, inset: (x: 5pt, y: 4pt), radius: 8pt, fill: c.transparentize(85%),
    stroke: if dash { (paint: c, thickness: 0.7pt, dash: "dashed") } else { 0.7pt + c },
    align(center, { set par(leading: 0.4em, justify: false); tm(name, size: 5.4pt, fill: c.darken(10%)); linebreak(); ti(sub, size: 4.8pt) }))
  let r(head, body) = reason({ tb(head, size: 5.2pt, fill: navy); linebreak(); tm(body, size: 4.8pt, fill: ink) })
  let arrow = align(center + horizon, text(fill: slate, size: 8pt)[→])
  grid(columns: (1.35fr, 12pt, 1fr), row-gutter: 4pt, align: horizon,
    r("natural end", "end_turn · stop_sequence · STOP · completed"), arrow, out("Answer / NeedsTools", "text, or an admitted tool batch", heal),
    r("length", "max_tokens · max_output_tokens · MAX_TOKENS\nmodel_context_window_exceeded · CONTINUATION"), arrow, out("OutputLimited", "partial text and calls: evidence only", gold),
    r("the model declines in its own words", "OpenAI refusal content"), arrow, out("Refused", "an outcome, not an error", navy),
    r("a safety filter", "Anthropic refusal · content_filter · SAFETY\nRECITATION · BLOCKLIST · SPII · promptFeedback"), arrow, out("Failure · ContentFiltered", "will not help unchanged", crash),
    r("a named provider fault", "pause_turn · MALFORMED_FUNCTION_CALL\nMISSING_THOUGHT_SIGNATURE · in-band error"), arrow, out("Failure · Provider / Protocol", "advice from the code", crash),
    r("a reason this version does not know", "OTHER · max_messages · steered · next month's"), arrow, out("UnrecognizedStop", "reason kept; the caller decides", slate, dash: true),
  )
}

#let fig-retry-budget() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.4
  let sx = 10.4 / 60
  let y = 1.3
  line((x0, y), (x0 + 60 * sx, y), stroke: 0.5pt + slate)
  for s in (0, 10, 20, 30, 40, 50, 60) {
    line((x0 + s * sx, y), (x0 + s * sx, y - 0.07), stroke: 0.5pt + slate)
    content((x0 + s * sx, y - 0.1), t(str(s) + " s", size: 4.8pt, fill: slate), anchor: "north")
  }
  // deadline
  let xd = x0 + 45 * sx
  line((xd, 0.9), (xd, 2.75), stroke: (paint: crash, thickness: 0.7pt, dash: "dashed"))
  content((xd, 2.8), t("one monotonic deadline: 45 s for calls and waits", size: 4.8pt, fill: crash), anchor: "south")
  let call(a, b, label) = {
    rect((x0 + a * sx, y + 0.15), (x0 + b * sx, y + 0.45), radius: 0.06, fill: navy.transparentize(40%), stroke: none)
    content((x0 + (a + b) / 2 * sx, y + 0.3), t(label, size: 4.8pt, fill: paper))
  }
  let wait(a, b, label, c) = {
    rect((x0 + a * sx, y + 0.2), (x0 + b * sx, y + 0.4), radius: 0.1, fill: c.transparentize(65%), stroke: none)
    content((x0 + (a + b) / 2 * sx, y + 0.55), t(label, size: 4.8pt, fill: c.darken(15%)), anchor: "south")
  }
  call(0, 4, "429")
  wait(4, 6, "Retry-After 2", gold)
  call(6, 30, "attempt 2 · streams, then 503")
  wait(30, 33, "backoff", slate)
  call(33, 38, "503")
  // unaffordable delay
  rect((x0 + 38 * sx, y + 0.2), (x0 + 60 * sx, y + 0.4), radius: 0.1, fill: none, stroke: (paint: crash, thickness: 0.5pt, dash: "dotted"))
  content((x0 + 46 * sx, y + 0.55), t("Retry-After 30: does not fit", size: 4.8pt, fill: crash), anchor: "south-west")
  content((x0 + 30 * sx, y - 0.45), tb("→ return the original 503 failure; never shorten the provider's wait", size: 4.9pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Classification and transcription
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 11 — Abstractions and leaks
// ═════════════════════════════════════════════════════════════

#let fig-leaks() = {
  let panel(title, c, rows, verdict) = box(width: 100%, inset: 6pt, radius: 4pt, fill: c.transparentize(92%), stroke: 0.6pt + c, {
    set par(leading: 0.45em, justify: false, first-line-indent: 0pt)
    align(center, tb(title, size: 5.6pt, fill: c.darken(15%)))
    v(1pt)
    for (k, v) in rows { tm(k, size: 4.8pt, fill: navy); h(3pt); t(v, size: 4.8pt); linebreak() }
    v(1pt)
    align(center, ti(verdict, size: 4.8pt, fill: c.darken(15%)))
  })
  grid(columns: (1fr, 1fr, 1fr), column-gutter: 6pt,
    panel("Lowest common denominator", slate, (("API:", "only what all providers share"), ("stop:", "not offered at all"), ("thinking:", "not offered at all")), "safe, and blind to every difference"),
    panel("Translate, and drop the rest", gold, (("API:", "one shape for everything"), ("stop:", "removed for a provider without it"), ("result:", "the call succeeds")), "the caller never learns what was lost"),
    panel("Refuse before effects", heal, (("API:", "one shape, per-provider admission"), ("stop:", "PrepareError before any byte"), ("result:", "nothing sent, the reason named")), "differences surface as types"),
  )
}


// ═════════════════════════════════════════════════════════════
//  Replay of sealed reasoning
// ═════════════════════════════════════════════════════════════

#let fig-replay-blocks() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let blocks = (
    ("thinking", "text + signature", "sup"),
    ("text", "\"Let me check.\"", "ok"),
    ("future_block", "a type not yet known", "ghost"),
    ("redacted_thinking", "encrypted data", "sup"),
    ("tool_use", "rebuilt: id, name, input", "ok"),
  )
  let col(x0, title, c) = content((x0 + 1.8, 3.55), tb(title, size: 5.4pt, fill: c))
  col(0, "the provider's response, in order", navy)
  col(4.6, "the next request: same order; reasoning and text verbatim", heal)
  for (i, (ty, inner, stv)) in blocks.enumerate() {
    let y = 3.05 - i * 0.55
    let s = S(stv)
    for x0 in (0, 4.6) {
      rect((x0, y - 0.21), (x0 + 3.6, y + 0.21), radius: 0.06, fill: s.fill, stroke: stk(stv, w: 0.5pt))
      content((x0 + 0.1, y), tm(ty, size: 4.8pt, fill: s.text), anchor: "west")
      content((x0 + 3.5, y), t(inner, size: 4.8pt, fill: ink), anchor: "east")
    }
    line((3.65, y), (4.55, y), stroke: 0.5pt + heal, mark: arrow-mark(heal))
  }
  // padlocks on sealed blocks
  padlock((3.85, 3.05 + 0.18), c: gold)
  padlock((3.85, 3.05 - 3 * 0.55 + 0.18), c: gold)
  content((8.4, 3.15), ti("signatures checked", size: 4.8pt), anchor: "west")
  content((8.4, 2.95), ti("by the provider", size: 4.8pt), anchor: "west")
  content((8.4, 2.05), ti("unknown block:", size: 4.8pt), anchor: "west")
  content((8.4, 1.85), ti("carried, not parsed", size: 4.8pt), anchor: "west")
  // the naive alternative
  rect((0, -0.35), (11.2, 0.15), radius: 0.08, fill: crash-soft.lighten(30%), stroke: (paint: crash, thickness: 0.5pt, dash: "dashed"))
  content((0.15, -0.1), tb("×", size: 7pt, fill: crash), anchor: "west")
  content((0.5, -0.1), t("rebuilt from visible text and calls: thinking lost or moved, signatures missing → the provider rejects the request (400)", size: 4.8pt, fill: crash), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  Deployment
// ═════════════════════════════════════════════════════════════

#let fig-architecture() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // application boundary
  rect((0, 0), (7.6, 4.3), radius: 0.15, fill: navy-soft.lighten(60%), stroke: (paint: navy, thickness: 0.6pt, dash: "dashed"))
  content((0.2, 4.1), tb("the application · one supervision tree", size: 5.4pt, fill: navy), anchor: "west")
  let bx(x, y, w, h, title, sub, stv) = {
    let s = S(stv)
    rect((x, y), (x + w, y + h), radius: 0.08, fill: s.fill, stroke: stk(stv, w: 0.6pt))
    content((x + w / 2, y + h - 0.2), tb(title, size: 5.2pt, fill: s.text))
    content((x + w / 2, y + h - 0.42), t(sub, size: 4.8pt, fill: s.text))
  }
  bx(0.25, 2.8, 2.3, 1.0, "agent runtime", "loop · approvals · budgets", "sup")
  bx(2.75, 2.8, 2.1, 1.0, "conversation store", "history and turns", "ok")
  bx(5.05, 2.8, 2.3, 1.0, "tool code", "authorized effects", "heal")
  bx(0.25, 1.35, 2.3, 1.0, "durable job queue", "retries · snoozes", "ok")
  bx(2.75, 1.35, 2.1, 1.0, "model-call library", "prepare · run · stream", "dark")
  bx(5.05, 1.35, 2.3, 1.0, "observers", "lifecycle facts, no content", "ghost")
  bx(2.75, 0.2, 2.1, 0.85, "HTTP client", "owned and supervised", "ok")
  line((2.57, 3.3), (2.73, 3.3), stroke: 0.6pt + slate)
  line((1.4, 2.78), (2.8, 2.37), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((1.4, 1.33), (2.73, 1.6), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((4.87, 1.85), (5.03, 1.85), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"), mark: arrow-mark(slate))
  line((3.8, 1.33), (3.8, 1.07), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((4.0, 2.78), (6.2, 2.78), stroke: none)
  // providers
  for (i, (n, sub)) in (("Anthropic", "Messages"), ("OpenAI", "Responses"), ("Google", "GenerateContent")).enumerate() {
    let y = 3.2 - i * 1.15
    rect((8.9, y), (11.2, y + 0.8), radius: 0.08, fill: gold-soft, stroke: 0.6pt + gold)
    content((10.05, y + 0.55), tb(n, size: 5.2pt))
    content((10.05, y + 0.3), t(sub, size: 4.8pt, fill: slate))
    line((4.87, 0.6), (8.3, 0.6), (8.88, y + 0.4), stroke: 0.5pt + gold, mark: arrow-mark(gold))
  }
  content((6.2, 0.68), t("HTTPS + SSE", size: 4.8pt, fill: gold.darken(15%)), anchor: "south")
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
