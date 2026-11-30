// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the Relay booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local drawing primitives ─────────────────────────────────

// A labelled box from corner a to corner b, in a semantic state
#let card(a, b, title, sub: none, state: "ok", size: 5.6pt, sub-size: 4.8pt, name: none, dashed: false) = {
  import cetz.draw: *
  let s = S(state)
  let st = if dashed { (paint: s.stroke, thickness: 0.6pt, dash: "densely-dashed") } else { 0.6pt + s.stroke }
  rect(a, b, radius: 0.07, fill: s.fill, stroke: st, name: name)
  let cx = (a.at(0) + b.at(0)) / 2
  let cy = (a.at(1) + b.at(1)) / 2
  if sub == none {
    content((cx, cy), tb(title, size: size, fill: s.text))
  } else {
    content((cx, cy + 0.11), tb(title, size: size, fill: s.text))
    content((cx, cy - 0.13), t(sub, size: sub-size, fill: s.text.lighten(10%)))
  }
}

// A horizontal message arrow with a label above it
#let msg(x1, x2, y, label, c: navy, dashed: false, size: 4.9pt, below: none, lfill: none, bg: true) = {
  import cetz.draw: *
  let st = if dashed { (paint: c, thickness: 0.6pt, dash: "dashed") } else { 0.6pt + c }
  line((x1, y), (x2, y), stroke: st, mark: arrow-mark(c))
  let lc = if lfill == none { c } else { lfill }
  let body = t(label, size: size, fill: lc)
  if bg { body = box(fill: paper, inset: (x: 1.5pt, y: 0.5pt), body) }
  content(((x1 + x2) / 2, y + 0.05), body, anchor: "south")
  if below != none {
    content(((x1 + x2) / 2, y - 0.05), ti(below, size: 4.8pt), anchor: "north")
  }
}

// A sequence-diagram participant head and lifeline
#let lane(x, top, bottom, name, sub: none, state: "ok", w: 1.7) = {
  import cetz.draw: *
  let s = S(state)
  rect((x - w / 2, top), (x + w / 2, top + 0.5), radius: 0.07, fill: s.fill, stroke: 0.6pt + s.stroke)
  if sub == none {
    content((x, top + 0.25), tb(name, fill: s.text))
  } else {
    content((x, top + 0.33), tb(name, fill: s.text))
    content((x, top + 0.13), t(sub, size: 4.8pt, fill: s.text))
  }
  line((x, top), (x, bottom), stroke: (paint: slate.lighten(20%), thickness: 0.45pt, dash: "dashed"))
}

// A small numbered gold step marker
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

// Small rounded pill with a label
#let pill(pos, body, state: "ok", w: 1.2, h: 0.3, size: 5pt) = {
  import cetz.draw: *
  let s = S(state)
  let (x, y) = pos
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: h / 2, fill: s.fill, stroke: 0.55pt + s.stroke)
  content(pos, tb(body, size: size, fill: s.text))
}

// fletcher state used across state machines
#let st-node(name, sub, c, w: 62pt) = box(width: w, inset: (y: 5pt), radius: 10pt,
  fill: c.transparentize(85%), stroke: 0.8pt + c,
  align(center, { set par(leading: 0.4em, justify: false); tb(name, size: 6pt, fill: c.darken(10%)); if sub != none { linebreak(); ti(sub, size: 4.8pt) } }))
#let el(body, c: slate) = t(body, size: 4.9pt, fill: c)

// ═════════════════════════════════════════════════════════════
//  COVER ART
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  for i in range(120) {
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let x = calc.rem(seed, 1520) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let y = calc.rem(seed, 1300) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let r = 0.12 + calc.rem(seed, 30) / 100
    circle((x, y), radius: r, fill: paper.transparentize(55% + calc.rem(i, 4) * 10%), stroke: none)
  }
  let glow(p, r, c) = {
    for k in range(4) {
      circle(p, radius: r + (4 - k) * 1.1, fill: c.transparentize(88% + k * 2%), stroke: none)
    }
  }
  // the host on the left, servers on the right, one wire between
  let host = (34, 70)
  let servers = ((112, 108), (124, 84), (124, 56), (112, 32))
  let bus-x = 76
  let edge-st = 0.55pt + gold.lighten(20%).transparentize(30%)
  line(host, (bus-x, 70), stroke: 0.9pt + gold.lighten(10%))
  line((bus-x, 32), (bus-x, 108), stroke: 0.9pt + gold.lighten(10%))
  for s in servers {
    line((bus-x, s.at(1)), s, stroke: edge-st)
  }
  glow(host, 5, gold)
  rect((host.at(0) - 6, host.at(1) - 4.5), (host.at(0) + 6, host.at(1) + 4.5), radius: 1.2, fill: gold, stroke: none)
  for (i, s) in servers.enumerate() {
    let c = if i == 2 { heal.lighten(25%) } else { rgb("#9fb6d4") }
    glow(s, 2.6, c)
    circle(s, radius: 2.6, fill: c, stroke: none)
  }
  // envelopes in flight along the wire
  for (x, y) in ((52, 70), (76, 92), (98, 56)) {
    rect((x - 2.6, y - 1.8), (x + 2.6, y + 1.8), fill: paper.transparentize(10%), stroke: 0.4pt + gold)
    line((x - 2.6, y + 1.8), (x, y - 0.3), (x + 2.6, y + 1.8), stroke: 0.4pt + gold)
  }
  circle(host, radius: 13, stroke: (paint: gold.transparentize(60%), thickness: 0.4pt, dash: "dotted"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — Why a protocol
// ═════════════════════════════════════════════════════════════

#let fig-nxm() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let apps = ("Chat", "IDE", "Agent")
  let svcs = ("Files", "Tickets", "Database", "Search")
  // ── left: point-to-point adapters
  content((2.5, 3.85), tb("Without a protocol", size: 6.2pt, fill: crash))
  for (i, a) in apps.enumerate() {
    let y = 2.9 - i * 1.0
    for (j, s) in svcs.enumerate() {
      let y2 = 3.15 - j * 0.85
      line((0.95, y), (4.0, y2), stroke: 0.45pt + crash.lighten(35%))
    }
  }
  for (i, a) in apps.enumerate() {
    card((0.05, 2.9 - i * 1.0 - 0.2), (0.95, 2.9 - i * 1.0 + 0.2), a, state: "ok", size: 5.2pt)
  }
  for (j, s) in svcs.enumerate() {
    card((4.0, 3.15 - j * 0.85 - 0.2), (5.05, 3.15 - j * 0.85 + 0.2), s, state: "off", size: 5.2pt)
  }
  content((2.5, 0.12), ti("3 × 4 = 12 adapters, each its own contract", fill: crash), anchor: "north")

  line((5.6, -0.2), (5.6, 4.0), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))

  // ── right: one protocol
  content((8.65, 3.85), tb("With one protocol", size: 6.2pt, fill: heal))
  rect((7.95, 0.45), (8.35, 3.35), radius: 0.2, fill: gold-soft, stroke: 0.7pt + gold)
  content((8.15, 1.9), text(font: sans-semi, size: 5.4pt, fill: gold.darken(25%), tracking: 0.12em)[#std.rotate(-90deg, reflow: true)[MCP]])
  for (i, a) in apps.enumerate() {
    let y = 2.9 - i * 1.0
    card((6.15, y - 0.2), (7.05, y + 0.2), a, state: "ok", size: 5.2pt)
    line((7.05, y), (7.95, y), stroke: 0.6pt + heal, mark: arrow-mark(heal))
    content((7.5, y + 0.05), t("client", size: 4.8pt, fill: heal), anchor: "south")
  }
  for (j, s) in svcs.enumerate() {
    let y2 = 3.15 - j * 0.85
    line((8.35, y2), (9.95, y2), stroke: 0.6pt + heal)
    card((9.95, y2 - 0.2), (11.15, y2 + 0.2), s, state: "heal", size: 5.2pt)
  }
  content((10.55, 3.42), t("servers", size: 4.8pt, fill: heal), anchor: "south")
  content((8.65, 0.12), ti("3 + 4 = 7 implementations of one contract", fill: heal), anchor: "north")
})

#let fig-lineage() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.3
  let x1 = 11.3
  line((x0, 1.6), (x1, 1.6), stroke: 0.8pt + navy, mark: (end: "stealth", fill: navy, scale: 0.5))
  // events: (x, date, title, detail, above?, color)
  let ev = (
    (0.55, "2010", "JSON-RPC 2.0", "final text 2013-01-04", true, slate),
    (1.75, "2016-06", "Language Server", "Protocol, VS Code", false, slate),
    (3.0, "2024-11", "MCP announced", "revision 2024-11-05", true, navy),
    (4.3, "2025-03-26", "Streamable HTTP", "OAuth 2.1 framework", false, navy),
    (5.6, "2025-06-18", "Resource server,", "structured output", true, navy),
    (6.9, "2025-11-25", "Experimental tasks,", "URL elicitation", false, navy),
    (8.2, "2025-12", "Agentic AI", "Foundation (LF)", true, gold),
    (9.85, "2026-07-28", "Stateless, MRTR,", "subscriptions/listen", false, heal),
  )
  for (x, d, title, detail, above, c) in ev {
    circle((x, 1.6), radius: 0.09, fill: c, stroke: none)
    if above {
      line((x, 1.7), (x, 2.15), stroke: 0.45pt + c.lighten(30%))
      content((x, 2.2), tb(d, size: 5pt, fill: c), anchor: "south")
      content((x, 2.98), t(title, size: 4.9pt, fill: ink), anchor: "south")
      content((x, 2.73), ti(detail, size: 4.8pt), anchor: "south")
    } else {
      line((x, 1.5), (x, 1.05), stroke: 0.45pt + c.lighten(30%))
      content((x, 1.0), tb(d, size: 5pt, fill: c), anchor: "north")
      content((x, 0.68), t(title, size: 4.9pt, fill: ink), anchor: "north")
      content((x, 0.43), ti(detail, size: 4.8pt), anchor: "north")
    }
  }
  // Relay's pin
  rect((9.15, 2.1), (10.55, 2.55), radius: 0.07, fill: heal-soft, stroke: 0.6pt + heal)
  content((9.85, 2.325), tb("Relay pins this", size: 4.9pt, fill: heal))
  line((9.85, 2.1), (9.85, 1.72), stroke: 0.5pt + heal, mark: arrow-mark(heal))
})

#let fig-architecture() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // host
  rect((0, 0), (4.3, 3.6), radius: 0.15, fill: navy-soft.lighten(40%), stroke: 0.7pt + navy)
  content((2.15, 3.35), tb("Host · LLM application", size: 5.8pt, fill: navy))
  card((0.3, 2.35), (2.0, 2.95), "Model", sub: "chooses tools", state: "dark")
  card((2.3, 2.35), (4.0, 2.95), "User", sub: "chooses prompts", state: "ghost")
  for (i, n) in ("Client A", "Client B").enumerate() {
    let y = 1.45 - i * 0.95
    card((0.3, y - 0.27), (4.0, y + 0.27), n, sub: "one connection per server", state: "ok")
  }
  // servers
  let srv(y, name, prims, st) = {
    rect((6.6, y - 0.75), (11.3, y + 0.75), radius: 0.12, fill: S(st).fill, stroke: 0.7pt + S(st).stroke)
    content((6.75, y + 0.53), tb(name, size: 5.6pt, fill: S(st).text), anchor: "west")
    for (k, (p, who)) in prims.enumerate() {
      let x = 6.8 + k * 1.5
      rect((x, y - 0.55), (x + 1.38, y + 0.25), radius: 0.06, fill: paper, stroke: 0.5pt + mist.darken(20%))
      content((x + 0.69, y + 0.02), tb(p, size: 5pt))
      content((x + 0.69, y - 0.3), ti(who, size: 4.8pt))
    }
  }
  srv(2.45, "Server A", (("tools", "model"), ("resources", "application"), ("prompts", "user")), "sup")
  srv(0.55, "Server B", (("tools", "model"), ("resources", "application"), ("completion", "user input")), "sup")
  // wires
  line((4.0, 1.45), (6.6, 2.45), stroke: 0.7pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.45))
  line((4.0, 0.5), (6.6, 0.55), stroke: 0.7pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.45))
  content((5.0, 2.55), t("JSON-RPC over", size: 4.8pt, fill: gold.darken(20%)), anchor: "south")
  content((5.0, 2.33), t("stdio or HTTP", size: 4.8pt, fill: gold.darken(20%)), anchor: "south")
  content((5.3, 0.38), ti("requests carry their own", size: 4.8pt), anchor: "north")
  content((5.3, 0.15), ti("version and capabilities", size: 4.8pt), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — JSON-RPC and identity
// ═════════════════════════════════════════════════════════════

#let fig-envelope() = {
  let k(body) = text(fill: navy, body)
  let vv(body) = text(fill: gold.darken(20%), body)
  let block-card(title, c, body, note) = stack(dir: ttb, spacing: 0pt,
    block(width: 100%, inset: (x: 5pt, y: 3pt), radius: (top: 3pt), fill: c, text(font: sans-semi, size: 5.4pt, fill: paper, title)),
    block(width: 100%, inset: 5pt, radius: (bottom: 3pt), fill: codebg, stroke: 0.5pt + c.lighten(40%), align(left, {
      set par(leading: 0.45em, justify: false, first-line-indent: 0pt)
      set smartquote(enabled: false)
      text(font: mono, size: 5pt, fill: ink, body)
    })),
  )
  grid(columns: (1fr, 1fr), column-gutter: 8pt, row-gutter: 6pt,
    block-card("Request", navy, [
      {#k["jsonrpc"]: #vv["2.0"],\
      #h(4pt)#k["id"]: #vv[7],\
      #h(4pt)#k["method"]: #vv["tools/call"],\
      #h(4pt)#k["params"]: {#k["name"]: #vv["greet"],\
      #h(12pt)#k["arguments"]: {#k["name"]: #vv["Ada"]},\
      #h(12pt)#k["\_meta"]: {#k["…/protocolVersion"]: #vv["2026-07-28"],\
      #h(20pt)#k["…/clientCapabilities"]: {}}}}
    ], [id is a string or an integer, never null; it must not repeat while that request is unanswered]),
    block-card("Result response", heal, [
      {#k["jsonrpc"]: #vv["2.0"],\
      #h(4pt)#k["id"]: #vv[7],\
      #h(4pt)#k["result"]: {#k["resultType"]: #vv["complete"],\
      #h(12pt)#k["content"]: [{#k["type"]: #vv["text"], …}],\
      #h(12pt)#k["isError"]: #vv[false]}}
    ], [echoes the id; resultType is required in 2026-07-28: complete or input_required]),
    block-card("Error response", crash, [
      {#k["jsonrpc"]: #vv["2.0"],\
      #h(4pt)#k["id"]: #vv[7],\
      #h(4pt)#k["error"]: {#k["code"]: #vv[-32602],\
      #h(12pt)#k["message"]: #vv["Invalid params"]}}
    ], [result and error are exclusive; the id is absent when it could not be read]),
    block-card("Notification", gold, [
      {#k["jsonrpc"]: #vv["2.0"],\
      #h(4pt)#k["method"]: #vv["notifications/progress"],\
      #h(4pt)#k["params"]: {#k["progressToken"]: #vv["p1"],\
      #h(12pt)#k["progress"]: #vv[50], #k["total"]: #vv[100]}}
    ], [no id, so no reply: the sender can never learn whether it was understood]),
  )
}

#let fig-id-alias() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let row(y0, title, c, routed) = {
    content((0, y0 + 0.95), tb(title, size: 6pt, fill: c), anchor: "west")
    line((0.2, y0), (11.2, y0), stroke: 0.4pt + mist.darken(20%))
    rect((0.6, y0 + 0.12), (4.2, y0 + 0.48), radius: 0.06, fill: navy-soft, stroke: 0.5pt + navy)
    content((2.4, y0 + 0.3), t("request A · id 7 · slow handler", size: 4.9pt, fill: navy))
    line((4.2, y0 + 0.6), (4.2, y0 - 0.05), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"))
    content((4.2, y0 + 0.62), t("A cancelled", size: 4.8pt, fill: crash), anchor: "south")
    rect((5.0, y0 + 0.12), (10.9, y0 + 0.48), radius: 0.06, fill: navy-soft, stroke: 0.5pt + navy)
    content((7.4, y0 + 0.3), t("request B · id 7 again (before A's answer: not allowed)", size: 4.9pt, fill: navy))
    rect((5.0, y0 - 0.48), (7.7, y0 - 0.12), radius: 0.06, fill: mist, stroke: (paint: slate, thickness: 0.5pt, dash: "densely-dashed"))
    content((6.35, y0 - 0.3), t("A's handler, still finishing", size: 4.8pt, fill: slate))
    routed
  }
  row(2.6, "Routing by wire id", crash, {
    line((7.7, 2.3), (10.3, 2.3), stroke: 0.7pt + crash)
    line((10.3, 2.3), (10.3, 2.7), stroke: 0.7pt + crash, mark: arrow-mark(crash))
    content((10.55, 2.32), tb("×", size: 8pt, fill: crash))
    content((5.0, 1.98), t("A's late answer is sent as the response to id 7, in B's place", size: 4.8pt, fill: crash), anchor: "north-west")
  })
  row(0.2, "Routing by exchange (Relay)", heal, {
    content((2.4, -0.3), tm("exchange E1 · invocation I1", size: 4.8pt, fill: navy))
    content((9.85, -0.3), tm("exchange E2 · invocation I2", size: 4.8pt, fill: navy))
    line((7.7, -0.3), (7.95, -0.3), stroke: 0.6pt + heal, mark: arrow-mark(heal))
    circle((8.1, -0.3), radius: 0.11, fill: none, stroke: 0.6pt + heal)
    line((8.02, -0.38), (8.18, -0.22), stroke: 0.6pt + heal)
    content((5.0, -0.62), t("E1 is Done: A's output is dropped; B answers on E2", size: 4.8pt, fill: heal), anchor: "north-west")
    content((2.4, -0.62), ti("E1 stays as a closed record for a while", size: 4.8pt), anchor: "north")
  })
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Sessions and self-contained requests
// ═════════════════════════════════════════════════════════════

#let fig-eras() = {
  let legacy = diagram(
    spacing: (10pt, 15pt), node-inset: 0pt, edge-stroke: 0.6pt + slate,
    node((0, 0), st-node("AwaitingInitialize", none, slate, w: 78pt), name: <a>),
    node((0, 1), st-node("AwaitingInitialized", "version chosen", gold, w: 78pt), name: <b>),
    node((0, 2), st-node("Ready", "session id minted", heal, w: 78pt), name: <c>),
    node((0, 3), st-node("Closed", "DELETE or idle", crash, w: 78pt), name: <d>),
    edge(<a>, <b>, "-|>", label: el("initialize"), label-side: left),
    edge(<b>, <c>, "-|>", label: el("notifications/initialized"), label-side: left),
    edge(<c>, <d>, "-|>", label: el("end of session"), label-side: left),
  )
  let req(n) = box(width: 100%, inset: 4.5pt, radius: 3pt, fill: codebg, stroke: 0.5pt + navy.lighten(40%), {
    set par(leading: 0.42em, justify: false, first-line-indent: 0pt)
    align(left, text(font: mono, size: 4.9pt, fill: ink)[#text(fill: navy)[POST] #n\
    \_meta: version · capabilities · clientInfo])
  })
  let modern = box(width: 100%, {
    set par(first-line-indent: 0pt, justify: false)
    req("tools/list")
    v(-1pt)
    req("tools/call greet")
    v(-1pt)
    req("resources/read file:///a")
    v(1pt)
    box(width: 100%, inset: 4pt, radius: 3pt, stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"),
      align(center, ti([server/discover is optional; a wrong version gets -32022 with the supported list], size: 4.9pt)))
  })
  grid(columns: (1fr, 1fr), column-gutter: 14pt,
    [#align(center, tb("2025-11-25 and earlier · a session", size: 6pt, fill: gold.darken(10%)))
     #v(-2pt)
     #align(center, legacy)],
    [#align(center, tb("2026-07-28 · every request stands alone", size: 6pt, fill: heal))
     #v(2pt)
     #modern],
  )
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — The primitives
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Typed tool contracts
// ═════════════════════════════════════════════════════════════

#let fig-definition() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the definition
  rect((3.65, 2.4), (7.75, 3.8), radius: 0.1, fill: gold-soft, stroke: 0.8pt + gold)
  content((5.7, 3.58), tm("Definition(input, output)", size: 5.6pt, fill: ink))
  for (i, (l, c)) in (("name · \"greet\"", slate), ("input codec · Codec(String)", navy), ("output codec · Codec(String)", heal)).enumerate() {
    rect((3.85, 3.22 - i * 0.27 - 0.11), (7.55, 3.22 - i * 0.27 + 0.11), radius: 0.04, fill: paper, stroke: none)
    content((5.7, 3.22 - i * 0.27), t(l, size: 4.9pt, fill: c))
  }
  // three uses
  let use(x, title, sub, lines, st) = {
    card((x, 0.95), (x + 3.4, 1.55), title, sub: sub, state: st)
    for (i, l) in lines.enumerate() {
      content((x + 1.7, 0.75 - i * 0.24), tm(l, size: 4.8pt, fill: ink.lighten(15%)), anchor: "north")
    }
  }
  use(0.0, "Declaration", "tools/list", ("tool.declaration(d)", "inputSchema from codec", "outputSchema from codec"), "off")
  use(3.95, "Server handler", "tools/call, server side", ("tool.handle(d, fn(String) ->", "  Result(String, e))", "decode → handler → encode"), "ok")
  use(7.9, "Typed client call", "tools/call, client side", ("client.call(peer, d, \"Ada\")", "encode input · decode output", "→ Succeeded(\"Hello, Ada!\", _)"), "heal")
  line((4.6, 2.4), (1.7, 1.55), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((5.7, 2.4), (5.65, 1.55), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((6.8, 2.4), (9.6, 1.55), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((5.7, -0.08), ti("one value, three uses: the compiler checks that the handler and the call agree with the codecs", size: 4.9pt), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Multi round-trip requests
// ═════════════════════════════════════════════════════════════

#let fig-mrtr() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let top = 5.0
  let bot = -0.2
  lane(1.0, top, bot, "User", state: "ghost", w: 1.3)
  lane(3.6, top, bot, "Client", sub: "keeps a continuation", state: "heal", w: 1.9)
  lane(7.0, top, bot, "Server", sub: "keeps nothing", state: "sup")
  lane(10.2, top, bot, "Tool code", state: "ok", w: 1.5)
  step(1, (3.25, 4.55))
  msg(3.6, 7.0, 4.55, "tools/call · id 1 · arguments")
  msg(7.0, 10.2, 4.15, "run with arguments")
  msg(10.2, 7.0, 3.75, "needs a confirmation", c: gold, dashed: true)
  step(2, (3.25, 3.35))
  msg(7.0, 3.6, 3.35, "resultType: input_required", c: gold, dashed: true)
  content((5.25, 3.28), tm("inputRequests + signed requestState", size: 4.8pt, fill: gold.darken(20%)), anchor: "north")
  // continuation box
  rect((1.45, 2.15), (5.75, 2.85), radius: 0.07, fill: heal-soft, stroke: (paint: heal, thickness: 0.5pt, dash: "densely-dashed"))
  content((3.6, 2.68), tb("Continuation", size: 5pt, fill: heal))
  content((3.6, 2.37), tm("client · name · arguments · state · keys", size: 4.8pt, fill: heal))
  msg(3.6, 1.0, 1.85, "elicitation form", c: slate)
  msg(1.0, 3.6, 1.45, "answers", c: slate, dashed: true)
  step(3, (3.25, 0.95))
  msg(3.6, 7.0, 0.95, "tools/call · id 2 · same arguments", c: navy)
  content((5.3, 0.88), tm("+ inputResponses + requestState", size: 4.8pt, fill: navy), anchor: "north")
  content((7.1, 1.25), t("state verified, then run", size: 4.8pt, fill: heal), anchor: "west")
  msg(7.0, 10.2, 0.95, "", c: navy)
  content((8.6, 0.88), t("arguments + answers", size: 4.8pt, fill: navy), anchor: "north")
  msg(10.2, 3.6, 0.15, "resultType: complete", c: heal, dashed: true)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Transports
// ═════════════════════════════════════════════════════════════

#let fig-rebinding() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let top = 4.2
  let bot = -0.1
  lane(1.1, top, bot, "Browser page", sub: "from evil.example:8080", state: "crash", w: 1.9)
  lane(5.0, top, bot, "DNS", state: "off", w: 1.2)
  lane(9.4, top, bot, "Local MCP server", sub: "127.0.0.1:8080", state: "ok", w: 2.2)
  msg(1.1, 5.0, 3.75, "evil.example?", c: slate)
  msg(5.0, 1.1, 3.4, "203.0.113.9 · TTL 1 s", c: slate, dashed: true)
  content((1.2, 3.0), ti("page loads, waits for the TTL", size: 4.8pt), anchor: "west")
  msg(1.1, 5.0, 2.55, "evil.example? (again)", c: slate)
  msg(5.0, 1.1, 2.2, "127.0.0.1", c: crash, dashed: true)
  msg(1.1, 9.4, 1.45, "POST http://evil.example:8080/ · tools/call", c: crash)
  content((5.25, 1.38), box(fill: paper, inset: 1pt, tm("Host: evil.example:8080 · Origin: http://evil.example:8080", size: 4.8pt, fill: crash)), anchor: "north")
  // server checks
  rect((7.9, 0.15), (10.95, 0.85), radius: 0.07, fill: heal-soft, stroke: 0.6pt + heal)
  content((9.42, 0.64), tb("Host and Origin allow-lists", size: 5pt, fill: heal))
  content((9.42, 0.36), t("refuse it before any callback", size: 4.8pt, fill: heal))
  content((1.25, 0.75), ti("the browser sees one origin throughout,", size: 4.8pt), anchor: "west")
  content((1.25, 0.5), ti("so only the server can tell", size: 4.8pt), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Execution ownership
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Delivery evidence
// ═════════════════════════════════════════════════════════════

#let fig-evidence() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let stages = (
    (0.0, 2.1, "check settings", "and arguments"),
    (2.1, 4.0, "prepare request", "headers, metadata"),
    (4.0, 5.6, "connect", ""),
    (5.6, 7.8, "write request", "first byte leaves"),
    (7.8, 9.6, "await response", "server may act"),
    (9.6, 11.3, "validate reply", "id, version, size"),
  )
  for (a, b, l1, l2) in stages {
    rect((a + 0.04, 2.2), (b - 0.04, 2.8), radius: 0.06, fill: paper, stroke: 0.5pt + mist.darken(25%))
    content(((a + b) / 2, 2.6), t(l1, size: 4.9pt))
    if l2 != "" { content(((a + b) / 2, 2.38), ti(l2, size: 4.8pt)) }
  }
  line((0, 2.0), (11.3, 2.0), stroke: 0.5pt + slate, mark: (end: "stealth", fill: slate, scale: 0.4))
  // bands
  let band(a, b, c, title, fails) = {
    rect((a, 1.35), (b, 1.85), radius: 0.06, fill: c.transparentize(78%), stroke: 0.6pt + c)
    content(((a + b) / 2, 1.6), tb(title, size: 5.4pt, fill: c.darken(15%)))
    for (i, f) in fails.enumerate() {
      content(((a + b) / 2, 1.2 - i * 0.24), t(f, size: 4.8pt, fill: c.darken(10%)), anchor: "north")
    }
  }
  band(0.0, 5.6, heal, "NotSent", ("bad settings or arguments", "connection refused or failed", "timeout or cancel before sending", "local queue full"))
  band(5.6, 9.6, crash, "MaybeSent", ("timeout or cancel in flight", "connection lost", "reply too large or malformed"))
  band(9.6, 11.3, slate, "Completed", ("HTTP status", "JSON-RPC error", "tool results"))
  line((5.6, 0.2), (5.6, 2.85), stroke: (paint: gold, thickness: 0.7pt, dash: "dashed"))
  content((5.6, 2.9), tb("the boundary that matters", size: 5pt, fill: gold.darken(10%)), anchor: "south")
})

#let fig-deployment() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x, w, title, c) = {
    rect((x, 0), (x + w, 3.7), radius: 0.12, fill: c.transparentize(92%), stroke: (paint: c, thickness: 0.5pt, dash: "dashed"))
    content((x + w / 2, 3.5), tb(title, size: 5.6pt, fill: c.darken(10%)))
  }
  // A: local
  panel(0, 3.4, "Local tool process", navy)
  card((0.3, 2.45), (3.1, 3.1), "Host application", sub: "IDE, desktop chat", state: "ok")
  card((0.3, 0.9), (3.1, 1.55), "MCP server", sub: "child process", state: "sup")
  line((1.2, 2.45), (1.2, 1.55), stroke: 0.6pt + gold, mark: arrow-mark(gold))
  line((2.2, 1.55), (2.2, 2.45), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((1.15, 2.0), t("stdin", size: 4.8pt, fill: gold.darken(20%)), anchor: "east")
  content((2.25, 2.0), t("stdout", size: 4.8pt, fill: heal), anchor: "west")
  content((1.7, 0.6), ti("trust: the parent that spawned it", size: 4.8pt), anchor: "north")
  content((1.7, 0.35), ti("credentials: environment", size: 4.8pt), anchor: "north")
  // B: remote
  panel(3.7, 4.6, "Remote endpoint", heal)
  card((3.9, 2.55), (5.4, 3.15), "Client", state: "ok")
  card((5.9, 2.55), (8.1, 3.15), "Gateway", sub: "routes on Mcp-* headers", state: "off")
  line((5.4, 2.85), (5.9, 2.85), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((6.15, 2.55), (6.15, 0.65), stroke: 0.45pt + slate)
  for (i, y) in (1.75, 1.2, 0.65).enumerate() {
    line((6.15, y), (6.5, y), stroke: 0.45pt + slate, mark: arrow-mark(slate))
    card((6.5, y - 0.22), (8.1, y + 0.22), "replica " + str(i + 1), state: "heal", size: 5pt)
  }
  card((3.9, 1.0), (5.6, 1.6), "Authorization", sub: "server", state: "sup")
  line((4.65, 2.55), (4.65, 1.6), stroke: (paint: gold, thickness: 0.6pt, dash: "dashed"), mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.4))
  content((4.75, 2.1), t("token", size: 4.8pt, fill: gold.darken(20%)), anchor: "west")
  content((6.0, 0.25), ti("any replica with the shared key serves any request", size: 4.8pt), anchor: "north")
  // C: mounted
  panel(8.6, 3.0, "Mounted in an app", gold)
  rect((8.85, 0.6), (11.35, 3.15), radius: 0.08, fill: paper, stroke: 0.6pt + navy)
  content((10.1, 2.95), tb("Web application", size: 5pt, fill: navy))
  card((9.05, 2.05), (11.15, 2.6), "Router", state: "off", size: 5pt)
  card((9.05, 1.3), (10.05, 1.85), "/api", state: "ok", size: 5pt)
  card((10.15, 1.3), (11.15, 1.85), "/mcp", state: "heal", size: 5pt)
  content((10.1, 1.0), ti("shares login, tenants, data", size: 4.8pt))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Authorization
// ═════════════════════════════════════════════════════════════

#let fig-oauth() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let top = 5.3
  let bot = -0.1
  lane(1.0, top, bot, "MCP client", state: "ghost", w: 1.7)
  lane(5.6, top, bot, "MCP server", sub: "resource server", state: "heal", w: 2.0)
  lane(10.1, top, bot, "Authorization", sub: "server", state: "sup", w: 1.9)
  msg(1.0, 5.6, 4.85, "POST /mcp (no token)")
  msg(5.6, 1.0, 4.45, "401 · WWW-Authenticate: Bearer resource_metadata=…", c: crash, dashed: true, size: 4.8pt)
  msg(1.0, 5.6, 3.95, "GET /.well-known/oauth-protected-resource/mcp")
  msg(5.6, 1.0, 3.55, "resource · authorization_servers · scopes_supported", c: heal, dashed: true, size: 4.8pt)
  msg(1.0, 10.1, 3.0, "GET /.well-known/oauth-authorization-server", bg: true)
  msg(1.0, 10.1, 2.45, "authorize + PKCE + resource=https://mcp.example.com/mcp", bg: true)
  msg(10.1, 1.0, 2.0, "code + iss → token (aud = that resource)", c: gold, dashed: true, bg: true)
  msg(1.0, 5.6, 1.35, "POST /mcp · Authorization: Bearer …")
  content((5.75, 1.0), t("verifier → admit → context", size: 4.8pt, fill: heal), anchor: "west")
  msg(5.6, 1.0, 0.5, "200 · result", c: heal, dashed: true)
  // what relay does
  rect((4.5, 5.0), (6.7, 5.25), radius: 0.05, fill: none, stroke: none)
  content((6.1, 0.45), ti("Relay implements the server column;", size: 4.8pt), anchor: "west")
  content((6.1, 0.2), ti("its client flow is designed, not built", size: 4.8pt), anchor: "west")
})

#let fig-admission() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let stages = (
    (0.0, "parse", "Bearer header", "Relay", "heal"),
    (1.95, "verify", "signature, issuer, expiry", "application", "sup"),
    (3.9, "admit", "audience == [resource], scopes ⊇ required", "Relay", "heal"),
    (5.85, "context", "Grant → native context", "application", "sup"),
    (7.8, "tool access", "visible · callable", "application", "sup"),
    (9.75, "handler", "input-dependent checks", "application", "sup"),
  )
  for (i, (x, name, sub, owner, st)) in stages.enumerate() {
    card((x, 1.9), (x + 1.6, 2.7), name, state: st)
    content((x + 0.8, 1.78), ti(owner, size: 4.8pt, fill: S(st).stroke.darken(10%)), anchor: "north")
    if i < stages.len() - 1 {
      line((x + 1.6, 2.3), (x + 1.95, 2.3), stroke: 0.6pt + navy, mark: arrow-mark(navy))
    }
  }
  // subs above
  content((0.8, 2.85), t("Bearer header", size: 4.8pt, fill: slate), anchor: "south")
  content((2.75, 2.85), t("signature, expiry", size: 4.8pt, fill: slate), anchor: "south")
  content((4.7, 3.1), t("audience = [resource]", size: 4.8pt, fill: heal), anchor: "south")
  content((4.7, 2.85), t("required scopes present", size: 4.8pt, fill: heal), anchor: "south")
  content((6.65, 2.85), t("Grant → context", size: 4.8pt, fill: slate), anchor: "south")
  content((8.6, 2.85), t("visible · callable", size: 4.8pt, fill: slate), anchor: "south")
  content((10.55, 2.85), t("per-input rules", size: 4.8pt, fill: slate), anchor: "south")
  // refusals
  let refuse(x, lines) = {
    for (i, l) in lines.enumerate() {
      content((x + 0.8, 1.2 - i * 0.24), t(l, size: 4.8pt, fill: crash), anchor: "north")
    }
    line((x + 0.8, 1.5), (x + 0.8, 1.25), stroke: 0.5pt + crash, mark: arrow-mark(crash))
  }
  refuse(0.0, ("401, no error code",))
  refuse(1.95, ("401 invalid_token", "503 if unavailable"))
  refuse(3.9, ("401 invalid_token", "403 insufficient_scope"))
  refuse(5.85, ("the response", "it returns"))
  refuse(7.8, ("-32602, same as", "an unknown tool"))
  refuse(9.75, ("isError result",))
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
