// ─────────────────────────────────────────────────────────────
//  Figures: every diagram and chart in the HTTP Gun booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local drawing primitives ─────────────────────────────────

// A labelled box with its lower-left corner at (x, y)
#let cell(x, y, w, h, body, state: "ok", sub: none, size: 5.4pt, radius: 0.08) = {
  import cetz.draw: *
  let s = S(state)
  rect((x, y), (x + w, y + h), radius: radius, fill: s.fill, stroke: stk(state))
  if sub == none {
    content((x + w / 2, y + h / 2), tb(body, size: size, fill: s.text))
  } else {
    content((x + w / 2, y + h / 2 + 0.11), tb(body, size: size, fill: s.text))
    content((x + w / 2, y + h / 2 - 0.13), t(sub, size: 4.8pt, fill: s.text.lighten(10%)))
  }
}

// A message arrow between two lifelines at height y
#let msg(y, x1, x2, label, c: navy, dash: none, side: "above", size: 4.9pt, mono: false) = {
  import cetz.draw: *
  let st = if dash == none { 0.7pt + c } else { (paint: c, thickness: 0.7pt, dash: dash) }
  line((x1, y), (x2, y), stroke: st, mark: arrow-mark(c))
  let mid = ((x1 + x2) / 2, y + if side == "above" { 0.1 } else { -0.1 })
  let body = if mono { tm(label, size: size, fill: c) } else { t(label, size: size, fill: c) }
  content(mid, body, anchor: if side == "above" { "south" } else { "north" })
}

// Lifeline heads and dashed lifelines for a sequence diagram
#let lifelines(lanes, top, bottom) = {
  import cetz.draw: *
  for (x, name, sub, st) in lanes {
    let s = S(st)
    rect((x - 0.9, top), (x + 0.9, top + 0.55), radius: 0.08, fill: s.fill, stroke: 0.7pt + s.stroke)
    content((x, top + 0.36), tb(name, fill: s.text))
    content((x, top + 0.15), t(sub, size: 4.6pt, fill: s.text))
    line((x, top), (x, bottom), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  }
}

#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

#let cross(pos, c: crash, size: 9pt) = cetz.draw.content(pos, tb("×", size: size, fill: c))

// Card for fletcher nodes
#let card(body, fill: paper, stroke: slate, width: auto, dash: none) = box(
  width: width, inset: (x: 6pt, y: 4pt), radius: 3pt, fill: fill,
  stroke: if dash == none { 0.7pt + stroke } else { (paint: stroke, thickness: 0.7pt, dash: dash) },
  { set par(justify: false, leading: 0.42em, first-line-indent: 0pt); align(center, body) })

#let st-node(name, sub: none, state: "ok") = {
  let s = S(state)
  card(fill: s.fill, stroke: s.stroke, dash: if state in ("off", "ghost") { "dashed" } else { none }, {
    tb(name, size: 5.8pt, fill: s.text)
    if sub != none { linebreak(); ti(sub, size: 4.8pt, fill: s.text.lighten(15%)) }
  })
}

#let mark-dot(pos, ok) = {
  import cetz.draw: *
  let st = if ok { "heal" } else { "crash" }
  circle(pos, radius: 0.2, fill: S(st).fill, stroke: stk(st))
  content(pos, text(font: "DejaVu Sans Mono", size: 6pt, fill: S(st).text, if ok { "✓" } else { "×" }))
}

#let el(body, c: slate) = t(body, size: 4.8pt, fill: c)

// ═════════════════════════════════════════════════════════════
//  COVER AND TITLE ART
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
    circle((x, y), radius: r, fill: paper.transparentize(60% + calc.rem(i, 4) * 9%), stroke: none)
  }
  // Lanes: three origins flowing into connections
  let ys = (96, 78, 60)
  let cols = (gold, rgb("#9fb6d4"), heal.lighten(35%))
  for (i, y) in ys.enumerate() {
    line((10, y), (142, y), stroke: 0.4pt + cols.at(i).transparentize(55%))
    for k in range(5 - i) {
      let x = 18 + k * 9
      rect((x, y - 2.2), (x + 6, y + 2.2), radius: 1, fill: cols.at(i).transparentize(25%), stroke: none)
    }
  }
  // the pool gate
  rect((66, 52), (84, 104), radius: 3, fill: none, stroke: 0.7pt + gold.transparentize(20%))
  // one multiplexed connection on the right
  for (i, y) in ys.enumerate() {
    bezier((84, y), (118, 78), (100, y), (104, 78), stroke: 0.6pt + cols.at(i).transparentize(30%))
  }
  circle((122, 78), radius: 4.2, fill: gold, stroke: none)
  for k in range(4) {
    circle((122, 78), radius: 4.2 + (4 - k) * 1.2, fill: gold.transparentize(88% + k * 2%), stroke: none)
  }
  // a refused request falling away
  rect((50, 40), (56, 44.4), radius: 1, fill: crash.lighten(10%), stroke: none)
  line((56, 42.2), (64, 36), stroke: (paint: crash.lighten(20%), thickness: 0.5pt, dash: "dotted"))
})

#let title-mark() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  for (i, c) in (navy, gold, heal).enumerate() {
    let y = 0.9 - i * 0.45
    for k in range(3 - i) {
      rect((k * 0.55, y - 0.14), (k * 0.55 + 0.4, y + 0.14), radius: 0.06, fill: c.transparentize(30%), stroke: none)
    }
    bezier((1.9, y), (4.3, 0.45), (3.0, y), (3.3, 0.45), stroke: 0.6pt + c)
  }
  rect((1.75, -0.2), (2.05, 1.1), radius: 0.06, fill: none, stroke: 0.7pt + gold)
  circle((4.5, 0.45), radius: 0.22, fill: navy, stroke: none)
  content((4.5, 0.45), tb("1", size: 5pt, fill: paper))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — Semantics and wires
// ═════════════════════════════════════════════════════════════

#let fig-wires() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // semantics band
  rect((0, 3.6), (11.2, 4.35), radius: 0.1, fill: gold-soft, stroke: 0.7pt + gold)
  content((5.6, 4.1), tb("HTTP semantics · RFC 9110", size: 6.2pt, fill: ink))
  content((5.6, 3.83), t("methods · status codes · fields · safe and idempotent methods · Retry-After", size: 4.9pt, fill: ink))
  // HTTP Gun band over H1 and H2
  rect((0, 2.95), (7.4, 3.45), radius: 0.08, fill: navy, stroke: none)
  content((3.7, 3.2), tb("HTTP Gun · pooling, streaming, deadlines, evidence, destinations, fixtures", size: 5pt, fill: paper))
  let cols = (
    (0, "HTTP/1.1", "RFC 9112", "text messages; one exchange", "at a time per connection", "TLS (for https)", "TCP", "ok"),
    (3.8, "HTTP/2", "RFC 9113", "binary frames; many streams", "multiplexed on one connection", "TLS + ALPN", "TCP", "ok"),
    (7.6, "HTTP/3", "RFC 9114", "frames on QUIC streams;", "loss stalls one stream only", "QUIC (TLS 1.3 inside)", "UDP", "ghost"),
  )
  for (x, name, rfc, d1, d2, sec, tr, st) in cols {
    let s = S(st)
    rect((x, 1.75), (x + 3.6, 2.8), radius: 0.08, fill: s.fill, stroke: stk(st))
    content((x + 1.8, 2.58), tb(name + " · " + rfc, size: 5.6pt, fill: s.text))
    content((x + 1.8, 2.3), t(d1, size: 4.8pt, fill: s.text))
    content((x + 1.8, 2.08), t(d2, size: 4.8pt, fill: s.text))
    rect((x, 1.05), (x + 3.6, 1.6), radius: 0.06, fill: paper, stroke: stk(if st == "ghost" { "ghost" } else { "off" }, w: 0.5pt))
    content((x + 1.8, 1.325), t(sec, size: 5pt, fill: slate))
    rect((x, 0.4), (x + 3.6, 0.9), radius: 0.06, fill: mist.lighten(30%), stroke: stk(if st == "ghost" { "ghost" } else { "off" }, w: 0.5pt))
    content((x + 1.8, 0.65), t(tr, size: 5pt, fill: slate))
  }
  // Gun bracket
  line((0, 0.15), (7.4, 0.15), stroke: 0.6pt + gold)
  line((0, 0.15), (0, 0.27), stroke: 0.6pt + gold)
  line((7.4, 0.15), (7.4, 0.27), stroke: 0.6pt + gold)
  content((3.7, 0.03), t("Gun and Cowlib (Erlang) parse and frame both wires", size: 4.9pt, fill: gold.darken(15%)), anchor: "north")
  content((9.4, 3.2), ti("not offered by HTTP Gun", size: 5pt), anchor: "center")
})

#let fig-hol() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 2.75
  let cA = navy
  let cB = gold
  let cC = heal
  let fr(x, y, w, c, h: 0.26) = rect((x, y - h / 2), (x + w, y + h / 2), radius: 0.03, fill: c.transparentize(25%), stroke: none)
  let lab(y, a, b) = {
    content((0, y + 0.1), tb(a, size: 5.6pt, fill: navy), anchor: "west")
    content((0, y - 0.14), ti(b, size: 4.7pt), anchor: "west")
  }
  line((x0, 0.0), (11.2, 0.0), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  content((11.2, -0.1), t("time", size: 4.8pt, fill: slate), anchor: "north-east")

  // Row 1: HTTP/1.1
  let y1 = 3.6
  lab(y1, "HTTP/1.1", "one exchange per connection")
  rect((x0, y1 - 0.25), (11.0, y1 + 0.25), radius: 0.05, fill: none, stroke: 0.4pt + mist.darken(15%))
  fr(x0 + 0.05, y1, 4.2, cA)
  content((x0 + 2.15, y1), tb("A · slow response", size: 5pt, fill: paper))
  fr(x0 + 4.35, y1, 1.3, cB)
  content((x0 + 5.0, y1), tb("B", size: 5pt, fill: paper))
  fr(x0 + 5.75, y1, 1.0, cC)
  content((x0 + 6.25, y1), tb("C", size: 5pt, fill: paper))
  content((x0 + 4.35, y1 - 0.33), ti("B and C wait for A, or need connections of their own", size: 4.7pt), anchor: "north-west")

  // Row 2: HTTP/2 over TCP
  let y2 = 2.25
  lab(y2, "HTTP/2", "one TCP byte stream")
  rect((x0, y2 - 0.25), (11.0, y2 + 0.25), radius: 0.05, fill: none, stroke: 0.4pt + mist.darken(15%))
  for (i, c) in (cA, cB, cC, cA, cB, cC).enumerate() { fr(x0 + 0.05 + i * 0.5, y2, 0.44, c) }
  cross((x0 + 3.27, y2), size: 10pt)
  rect((x0 + 3.5, y2 - 0.22), (x0 + 5.3, y2 + 0.22), fill: crash-soft.lighten(20%), stroke: (paint: crash, thickness: 0.5pt, dash: "dashed"))
  content((x0 + 4.4, y2), t("all streams stall", size: 4.8pt, fill: crash))
  for (i, c) in (cA, cB, cC, cA, cB, cC).enumerate() { fr(x0 + 5.4 + i * 0.47, y2, 0.41, c) }
  content((x0 + 3.27, y2 - 0.32), t("one lost packet", size: 4.7pt, fill: crash), anchor: "north")

  // Row 3: HTTP/3 over QUIC
  let y3 = 0.85
  lab(y3, "HTTP/3", "independent QUIC streams")
  for (k, c) in (cA, cB, cC).enumerate() {
    let y = y3 + 0.3 - k * 0.3
    for i in range(11) {
      let x = x0 + 0.05 + i * 0.75
      if k == 0 and i in (4, 5) { continue }
      fr(x, y, 0.55, c, h: 0.2)
    }
  }
  rect((x0 + 3.05, y3 + 0.19), (x0 + 4.5, y3 + 0.41), fill: crash-soft.lighten(20%), stroke: (paint: crash, thickness: 0.4pt, dash: "dashed"))
  content((x0 + 3.77, y3 + 0.3), t("loss: only A waits", size: 4.4pt, fill: crash))
  content((11.0, y3 - 0.47), ti("B and C keep flowing", size: 4.7pt, fill: heal), anchor: "east")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — Pools and lanes
// ═════════════════════════════════════════════════════════════

#let fig-lanes() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // pool frame
  rect((0, 0), (6.6, 3.9), radius: 0.15, fill: gold-soft.lighten(55%), stroke: 0.7pt + gold)
  content((0.15, 3.68), tb("Client pool · one FIFO lane per origin", size: 5.6pt, fill: gold.darken(20%)), anchor: "west")
  let lanes = (
    (2.95, "https · api.a.test · 443", ("r1", "r4", "r6"), "crash", "head waits for a connection"),
    (1.85, "https · api.b.test · 443", ("r2", "r5"), "heal", "head leased, next admitted"),
    (0.75, "http · 127.0.0.1 · 8080", ("r3",), "heal", ""),
  )
  for (y, origin, reqs, st, note) in lanes {
    content((0.2, y + 0.42), tm(origin, size: 4.8pt, fill: ink), anchor: "west")
    line((0.2, y), (5.2, y), stroke: 0.4pt + mist.darken(20%))
    for (i, r) in reqs.enumerate() {
      let x = 4.6 - i * 0.75
      let s = if i == 0 { st } else { "ok" }
      pnode("lane" + r, (x, y), r, state: s, r: 0.22, size: 4.8pt)
    }
    if note != "" { content((0.2, y - 0.38), ti(note, size: 4.5pt, fill: S(st).text), anchor: "west") }
    line((4.85, y), (6.55, y), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  }
  // connections
  let cx = 7.1
  // a.test: one busy H1 plus one preparing
  cell(cx, 2.68, 1.9, 0.62, "H1 · busy", state: "off", sub: "exclusive lease, r0")
  cell(cx + 2.05, 2.68, 1.9, 0.62, "preparing", state: "ghost", sub: "resolve · TCP · TLS")
  // b.test: H2 with streams
  rect((cx, 1.5), (cx + 3.95, 2.25), radius: 0.08, fill: navy-soft, stroke: 0.7pt + navy)
  content((cx + 0.1, 2.08), tb("H2 connection · streams 3 / 100", size: 5pt, fill: navy), anchor: "west")
  for k in range(3) {
    rect((cx + 0.15 + k * 0.62, 1.6), (cx + 0.67 + k * 0.62, 1.86), radius: 0.04, fill: heal-soft, stroke: 0.5pt + heal)
  }
  for k in range(3) {
    rect((cx + 2.0 + k * 0.62, 1.6), (cx + 2.52 + k * 0.62, 1.86), radius: 0.04, fill: paper, stroke: (paint: navy.lighten(40%), thickness: 0.4pt, dash: "dotted"))
  }
  // localhost: idle reusable H1
  cell(cx, 0.45, 1.9, 0.62, "H1 · idle", state: "heal", sub: "checked, reused")
  content((cx + 2.0, 0.76), ti("reuse before opening", size: 4.6pt), anchor: "west")
  content((cx + 2.0, 0.56), ti("another connection", size: 4.6pt), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Processes and bodies
// ═════════════════════════════════════════════════════════════

#let fig-backpressure() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // ── Left: eager forwarder
  content((2.65, 3.75), tb("Eager forwarding", size: 6.2pt, fill: crash))
  cell(0, 2.55, 1.3, 0.55, "Socket", state: "off")
  cell(2.0, 2.55, 1.4, 0.55, "Forwarder", state: "off")
  line((1.3, 2.82), (1.98, 2.82), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  line((3.4, 2.82), (4.0, 2.82), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  // overflowing mailbox
  rect((4.05, 0.5), (5.2, 3.3), radius: 0.1, fill: crash-soft.lighten(30%), stroke: 0.6pt + crash)
  for k in range(9) { envelope((4.62, 0.75 + k * 0.28), w: 0.5, h: 0.2, stroke: 0.4pt + crash) }
  content((4.62, 3.48), t("reader mailbox", size: 4.7pt, fill: crash), anchor: "south")
  content((2.0, 1.9), ti("bytes arrive at network speed;", size: 4.7pt, fill: crash), anchor: "north")
  content((2.0, 1.65), ti("the slow reader's mailbox", size: 4.7pt, fill: crash), anchor: "north")
  content((2.0, 1.4), ti("grows without bound", size: 4.7pt, fill: crash), anchor: "north")
  line((5.75, 0.2), (5.75, 3.9), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  // ── Right: demand
  content((8.65, 3.75), tb("Demand with one credit", size: 6.2pt, fill: heal))
  cell(6.1, 2.55, 1.3, 0.55, "Reader", state: "dark")
  cell(8.0, 2.55, 1.5, 0.55, "Response", state: "ok")
  cell(10.0, 2.55, 1.15, 0.55, "Socket", state: "off")
  msg(2.95, 7.4, 7.98, "next", c: navy, size: 4.6pt)
  msg(2.95, 9.5, 9.98, "credit 1", c: navy, size: 4.6pt)
  msg(2.65, 9.98, 9.5, "1 event", c: heal, side: "below", size: 4.6pt)
  msg(2.65, 7.98, 7.4, "chunk", c: heal, side: "below", size: 4.6pt)
  // bounded queue
  rect((8.0, 1.25), (9.5, 1.8), radius: 0.06, fill: paper, stroke: 0.6pt + heal)
  for k in range(3) { rect((8.12 + k * 0.45, 1.36), (8.47 + k * 0.45, 1.69), radius: 0.03, fill: heal-soft, stroke: none) }
  line((8.75, 2.55), (8.75, 1.82), stroke: 0.5pt + heal)
  content((8.75, 1.15), t("bounded retained queue", size: 4.6pt, fill: heal), anchor: "north")
  content((8.65, 0.75), ti("the response process asks the wire for one more", size: 4.7pt, fill: heal), anchor: "north")
  content((8.65, 0.5), ti("event only when its queue is empty and a read waits", size: 4.7pt, fill: heal), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Time
// ═════════════════════════════════════════════════════════════

#let fig-clocks() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.3
  let bar(y, a, b, c, label, dash: false, h: 0.3) = {
    rect((a, y - h / 2), (b, y + h / 2), radius: 0.05,
      fill: c.transparentize(if dash { 88% } else { 72% }),
      stroke: if dash { (paint: c, thickness: 0.5pt, dash: "dashed") } else { 0.5pt + c })
    content(((a + b) / 2, y), t(label, size: 4.7pt, fill: c.darken(25%)))
  }
  // events axis
  let ev = ((0.3, "entry"), (1.5, "admitted"), (3.8, "request sent"), (5.2, "head"), (9.2, "end"))
  line((x0, 0.4), (11.2, 0.4), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  for (x, l) in ev {
    line((x, 0.33), (x, 0.47), stroke: 0.6pt + slate)
    content((x, 0.25), t(l, size: 4.5pt, fill: slate), anchor: "north")
  }
  // request deadline
  bar(3.75, 0.3, 10.2, navy, "request deadline · 30 s unless the view sets one · enforced by the caller")
  line((10.2, 3.5), (10.2, 4.0), stroke: 0.8pt + crash)
  content((10.25, 4.0), t("+ 500 ms grace", size: 4.4pt, fill: crash), anchor: "south-west")
  // pool wait
  bar(3.2, 0.3, 1.5, gold, "pool 5 s")
  // connect
  bar(2.65, 1.5, 3.8, gold, "connect 5 s")
  content((3.9, 2.65), ti("DNS + TCP + TLS for a new connection", size: 4.6pt, fill: gold.darken(20%)), anchor: "west")
  // idle reads
  for (a, b) in ((3.9, 5.2), (5.4, 6.6), (6.9, 7.7), (8.0, 9.2)) { bar(2.1, a, b, heal, "idle", h: 0.26) }
  content((3.9, 1.75), ti("idle 30 s while a read waits; every event resets it", size: 4.6pt, fill: heal), anchor: "west")
  // chunks
  for x in (5.2, 6.6, 7.7, 9.2) { circle((x, 1.35), radius: 0.07, fill: heal, stroke: none) }
  content((5.05, 1.35), t("chunks", size: 4.5pt, fill: heal), anchor: "east")
  // pooled idle after release
  bar(0.95, 9.2, 11.1, slate, "pooled idle 60 s", dash: true, h: 0.26)
  content((9.1, 0.95), t("connection back in the pool →", size: 4.5pt, fill: slate), anchor: "east")
})

#let fig-caller-deadline() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let C = 1.3
  let P = 5.6
  lifelines((
    (C, "Caller", "deadline D", "dark"),
    (P, "Client process", "alive but stuck", "sup"),
  ), 4.4, 0.0)
  rect((P - 0.1, 0.9), (P + 0.1, 3.95), fill: crash-soft, stroke: (paint: crash, thickness: 0.4pt, dash: "dashed"))
  content((P + 0.2, 3.5), ti("a synchronous handler,", size: 4.6pt, fill: crash), anchor: "west")
  content((P + 0.2, 3.3), ti("a slow trust-store load …", size: 4.6pt, fill: crash), anchor: "west")
  step(1, (C - 0.4, 3.95))
  msg(3.95, C, P, "request · reply to alias a", c: navy, size: 4.6pt)
  // waiting bar on caller
  rect((C - 0.08, 1.6), (C + 0.08, 3.85), fill: navy.lighten(30%), stroke: none)
  line((C - 0.6, 2.2), (C + 0.6, 2.2), stroke: (paint: gold, thickness: 0.6pt, dash: "dashed"))
  content((C - 0.62, 2.2), t("D", size: 5pt, fill: gold), anchor: "east")
  line((C - 0.6, 1.6), (C + 0.6, 1.6), stroke: 0.8pt + crash)
  content((C - 0.62, 1.6), t("D + 500 ms", size: 4.6pt, fill: crash), anchor: "east")
  step(2, (C + 0.45, 1.35))
  content((C + 0.65, 1.4), tm("DeadlineExceeded · MaybeSent", size: 4.6pt, fill: crash), anchor: "west")
  content((C + 0.65, 1.15), t("returned by the caller itself; alias a deactivated", size: 4.6pt), anchor: "west")
  step(3, (P + 0.4, 0.65))
  line((P, 0.8), (C + 0.25, 0.8), stroke: (paint: slate, thickness: 0.7pt, dash: "dashed"))
  cross((C + 0.12, 0.8))
  content(((C + P) / 2 + 0.6, 0.6), t("late reply to a: dropped before any mailbox", size: 4.6pt, fill: slate), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Evidence and retries
// ═════════════════════════════════════════════════════════════

#let fig-evidence() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  rect((0, 0.9), (5.95, 3.3), radius: 0.12, fill: heal-soft.lighten(35%), stroke: (paint: heal, thickness: 0.5pt, dash: "dashed"))
  rect((6.15, 0.9), (11.2, 3.3), radius: 0.12, fill: crash-soft.lighten(35%), stroke: (paint: crash, thickness: 0.5pt, dash: "dashed"))
  content((0.15, 3.1), tb("NotSent", size: 6pt, fill: heal), anchor: "west")
  content((1.15, 3.1), ti("no byte of the request reached the peer", size: 4.8pt, fill: heal), anchor: "west")
  content((6.3, 3.1), tb("MaybeSent", size: 6pt, fill: crash), anchor: "west")
  content((7.55, 3.1), ti("the peer may have acted on it", size: 4.8pt, fill: crash), anchor: "west")
  let stages = (("validate", 0.15), ("admit", 1.3), ("resolve", 2.45), ("connect", 3.6), ("TLS", 4.75))
  for (l, x) in stages { cell(x, 2.15, 1.05, 0.45, l, state: "heal", size: 5pt) }
  for (i, (l, x)) in stages.enumerate() { if i < 4 { line((x + 1.05, 2.375), (x + 1.13, 2.375), stroke: 0.5pt + heal) } }
  // boundary
  line((6.05, 0.7), (6.05, 3.45), stroke: 1.2pt + gold)
  content((6.05, 3.5), tb("request handed to the wire", size: 5pt, fill: gold.darken(10%)), anchor: "south")
  let after = (("written?", 6.3), ("processed?", 7.55), ("head", 8.8), ("body", 10.0))
  for (l, x) in after { cell(x, 2.15, 1.05, 0.45, l, state: "crash", size: 5pt) }
  // examples
  content((0.15, 1.75), t("refused by policy · queue full · no connection in time", size: 4.6pt, fill: heal.darken(10%)), anchor: "west")
  content((0.15, 1.5), t("DNS failure · connection refused · TLS rejected · cancelled early", size: 4.6pt, fill: heal.darken(10%)), anchor: "west")
  content((6.3, 1.75), t("connection reset · peer closed · deadline passed", size: 4.6pt, fill: crash.darken(10%)), anchor: "west")
  content((6.3, 1.5), t("no bytes before the idle bound · cancelled mid-stream", size: 4.6pt, fill: crash.darken(10%)), anchor: "west")
  // exception arrow
  bezier((6.5, 0.55), (4.6, 1.05), (5.6, 0.45), (4.8, 0.6), stroke: 0.7pt + heal, mark: arrow-mark(heal))
  content((6.6, 0.55), t("except: a closing connection refuses before writing", size: 4.6pt, fill: heal), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Destinations
// ═════════════════════════════════════════════════════════════

#let fig-ssrf() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // ── Left: naive
  content((2.7, 4.55), tb("Check the name, connect later", size: 6.2pt, fill: crash))
  cell(0.1, 3.55, 5.2, 0.5, "url = http://img.attacker.test/x", state: "off", size: 4.9pt)
  cell(0.1, 2.65, 2.4, 0.62, "allowed host?", state: "ok", sub: "lookup 1: a public address")
  cell(2.9, 2.65, 2.4, 0.62, "client connects", state: "ok", sub: "lookup 2: 169.254.169.254")
  line((2.6, 3.55), (1.3, 3.27), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  line((2.5, 2.96), (2.88, 2.96), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  cell(1.5, 1.55, 3.0, 0.6, "metadata service", state: "crash", sub: "instance credentials")
  line((4.1, 2.65), (3.4, 2.17), stroke: 0.8pt + crash, mark: arrow-mark(crash))
  content((2.7, 1.3), ti("the second answer was never checked:", size: 4.7pt, fill: crash), anchor: "north")
  content((2.7, 1.07), ti("DNS rebinding, or a private address all along", size: 4.7pt, fill: crash), anchor: "north")
  line((5.65, 0.4), (5.65, 4.7), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  // ── Right: checked answer
  content((8.5, 4.55), tb("Check the answer you connect to", size: 6.2pt, fill: heal))
  let steps = (
    (3.75, "host and port allowed by every policy"),
    (3.15, "resolve A and AAAA once, within the connect budget"),
    (2.55, "classify every address; any refusal refuses all"),
    (1.95, "connect to the first admitted IP tuple"),
    (1.35, "TLS: SNI and certificate check use the original name"),
    (0.75, "the connection keeps its checked answer for reuse"),
  )
  for (i, (y, l)) in steps.enumerate() {
    rect((6.0, y - 0.22), (11.2, y + 0.22), radius: 0.06, fill: if i == 2 { gold-soft } else { heal-soft.lighten(25%) }, stroke: 0.5pt + heal)
    step(i + 1, (6.22, y))
    content((6.45, y), t(l, size: 4.8pt, fill: ink), anchor: "west")
    if i < 5 { line((8.6, y - 0.22), (8.6, y - 0.38), stroke: 0.5pt + heal) }
  }
  content((8.6, 0.3), ti("no second lookup, no fallback to Gun's own DNS", size: 4.7pt, fill: heal), anchor: "north")
})

#let fig-narrowing() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // client union
  rect((0, 0.3), (7.4, 3.9), radius: 0.3, fill: gold-soft.lighten(50%), stroke: 0.7pt + gold)
  content((0.2, 3.65), tb("Client policy · the union of every tenant's destinations", size: 5.4pt, fill: gold.darken(20%)), anchor: "west")
  content((0.2, 3.38), tm("config.require_view_destination", size: 4.8pt), anchor: "west")
  // tenant A
  rect((0.35, 0.6), (3.55, 3.05), radius: 0.25, fill: navy-soft.lighten(30%), stroke: 0.7pt + navy)
  content((1.95, 2.82), tb("view · tenant A", size: 5.2pt, fill: navy))
  content((1.95, 2.58), tm("only_hosts([\"erp.internal\"])", size: 4.6pt))
  mark-dot((1.4, 1.6), true)
  content((1.65, 1.6), t("erp.internal", size: 4.6pt), anchor: "west")
  // tenant B
  rect((3.85, 0.6), (7.05, 3.05), radius: 0.25, fill: navy-soft.lighten(30%), stroke: 0.7pt + navy)
  content((5.45, 2.82), tb("view · tenant B", size: 5.2pt, fill: navy))
  content((5.45, 2.58), tm("destination.default()", size: 4.6pt))
  mark-dot((4.6, 1.95), true)
  content((4.85, 1.95), t("public API", size: 4.6pt), anchor: "west")
  mark-dot((4.6, 1.2), false)
  content((4.85, 1.2), t("erp.internal (private)", size: 4.6pt), anchor: "west")
  // bare handle
  cell(8.0, 2.65, 3.2, 0.6, "bare client handle", state: "off", sub: "no view chose a destination")
  line((8.0, 2.95), (7.45, 2.95), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  cell(8.0, 1.65, 3.2, 0.6, "ViewDestinationRequired", state: "crash", sub: "NotSent · before any lookup")
  line((9.6, 2.65), (9.6, 2.27), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  content((8.0, 1.1), ti("a view only intersects:", size: 4.7pt), anchor: "west")
  content((8.0, 0.88), ti("it can refuse more, never admit more", size: 4.7pt), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — TLS identity
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Record and replay
// ═════════════════════════════════════════════════════════════

#let fig-cursor() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0, 3.75), tb("Script", size: 5.8pt, fill: navy), anchor: "west")
  let ex = (("0", "GET /orders", "200"), ("1", "POST /orders", "201"), ("2", "GET /orders/7", "200"))
  for (i, (n, r, s)) in ex.enumerate() {
    let x = 0 + i * 2.35
    let st = if i == 0 { "heal" } else { "ok" }
    rect((x, 2.85), (x + 2.2, 3.5), radius: 0.08, fill: S(st).fill, stroke: stk(st))
    content((x + 0.15, 3.32), tb(n, size: 5pt, fill: gold), anchor: "west")
    content((x + 1.1, 3.3), tm(r, size: 4.8pt))
    content((x + 1.1, 3.05), t("→ " + s, size: 4.7pt, fill: slate))
  }
  // cursor
  line((0.5, 2.3), (0.5, 2.8), stroke: 0.8pt + gold, mark: arrow-mark(gold))
  content((0.5, 2.22), tb("cursor", size: 4.8pt, fill: gold), anchor: "north")
  // requests
  let reqs = (
    (1.6, "GET /v2/orders", "PlaybackMismatch(0) · cursor stays", "crash"),
    (1.1, "GET /orders", "answered by 0 · cursor → 1", "heal"),
    (0.6, "test ends", "exchanges 1 and 2 never used", "off"),
  )
  for (y, r, out, st) in reqs {
    content((2.0, y), tm(r, size: 4.9pt, fill: ink), anchor: "east")
    line((2.1, y), (2.6, y), stroke: 0.5pt + slate, mark: arrow-mark(slate))
    content((2.7, y), t(out, size: 4.8pt, fill: S(st).text), anchor: "west")
  }
  // verdict
  rect((7.3, 0.25), (11.2, 2.0), radius: 0.1, fill: gold-soft.lighten(40%), stroke: 0.7pt + gold)
  content((7.45, 1.8), tm("testing.verify(client)", size: 5pt, fill: gold.darken(20%)), anchor: "west")
  content((7.45, 1.5), t("mismatched: [position 0, expected, actual]", size: 4.7pt), anchor: "west")
  content((7.45, 1.25), t("exhausted:  []", size: 4.7pt), anchor: "west")
  content((7.45, 1.0), t("unused:     [exchange 1, exchange 2]", size: 4.7pt), anchor: "west")
  content((7.45, 0.75), t("dropped:    0", size: 4.7pt), anchor: "west")
  content((7.45, 0.45), ti("the test fails even if the code swallowed the error", size: 4.5pt), anchor: "west")
})

#let fig-recording() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // requests reserving positions
  let rows = ((3.4, "R0", 0.75, 4.3), (2.85, "R1", 1.15, 5.2), (2.3, "R2", 1.55, 2.6))
  content((0, 3.95), tb("Live exchanges", size: 5.6pt, fill: navy), anchor: "west")
  line((0.3, 1.9), (6.0, 1.9), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  content((6.0, 1.8), t("time", size: 4.6pt, fill: slate), anchor: "north-east")
  for (i, (y, n, a, b)) in rows.enumerate() {
    content((0.2, y), tb(n, size: 5pt), anchor: "west")
    circle((a, y), radius: 0.11, fill: gold, stroke: none)
    content((a, y), tb(str(i), size: 4.4pt, fill: paper))
    rect((a + 0.14, y - 0.12), (b, y + 0.12), radius: 0.04, fill: navy-soft, stroke: 0.5pt + navy)
    rect((b - 0.25, y - 0.12), (b, y + 0.12), fill: heal, stroke: none)
  }
  content((0.75, 1.65), ti("position reserved before the request runs", size: 4.5pt, fill: gold.darken(10%)), anchor: "north-west")
  content((3.7, 1.42), ti("each completes in its own time", size: 4.5pt), anchor: "north-west")
  // staging
  rect((6.5, 2.0), (8.7, 3.9), radius: 0.1, fill: paper, stroke: (paint: slate, thickness: 0.6pt, dash: "dashed"))
  content((7.6, 3.7), tb("private staging area", size: 4.9pt, fill: slate))
  for (k, (n, y)) in (("0", 3.4), ("1", 2.85), ("2", 2.3)).enumerate() {
    rect((6.75, y - 0.15), (8.45, y + 0.15), radius: 0.03, fill: mist.lighten(20%), stroke: 0.4pt + slate)
    content((7.6, y), t("exchange " + n, size: 4.6pt, fill: slate))
  }
  for (y, b) in ((3.4, 4.3), (2.85, 5.2), (2.3, 2.6)) {
    line((b + 0.05, y), (6.48, y), stroke: (paint: slate, thickness: 0.4pt, dash: "dotted"))
  }
  // assembly
  cell(9.1, 2.65, 2.1, 0.6, "assemble 0, 1, 2", state: "sup", sub: "reservation order", size: 5pt)
  line((8.7, 2.95), (9.08, 2.95), stroke: 0.6pt + gold, mark: arrow-mark(gold))
  // publication
  cell(6.5, 0.4, 2.2, 0.75, "hard link", state: "ok", sub: "never replaces a file", size: 5pt)
  cell(9.0, 0.4, 2.2, 0.75, "rename", state: "ok", sub: "replaces atomically", size: 5pt)
  line((10.15, 2.65), (7.6, 1.17), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((10.15, 2.65), (10.1, 1.17), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  content((8.85, 0.18), ti("the commit point: atomic visibility, not power-loss durability", size: 4.6pt, fill: heal), anchor: "north")
})

#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))

// Remote signing during a TLS handshake
#let fig-signer() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let S1 = 1.0
  let C = 5.4
  let K = 9.9
  lifelines((
    (S1, "Server", "requires a client cert", "off"),
    (C, "Client TLS", "holds the certificate", "ok"),
    (K, "Signer", "HSM · KMS · process", "sup"),
  ), 4.3, 0.0)
  msg(3.95, S1, C, "CertificateRequest", c: navy)
  msg(3.5, C, K, "sign(transcript, hash, scheme)", c: gold.darken(10%))
  content((K + 0.12, 3.27), ti("key stays here", size: 4.6pt, fill: gold.darken(15%)), anchor: "west")
  msg(3.05, K, C, "signature", c: heal)
  msg(2.6, C, S1, "Certificate + CertificateVerify", c: heal)
  line((0.1, 2.2), (11.0, 2.2), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  content((0.1, 2.05), ti("or the signer refuses", size: 4.7pt, fill: crash), anchor: "north-west")
  msg(1.55, C, K, "sign(…)", c: gold.darken(10%))
  msg(1.15, K, C, "refused", c: crash)
  msg(0.75, C, S1, "handshake_failure alert", c: crash)
  rect((C - 2.1, 0.08), (C + 2.1, 0.48), radius: 0.06, fill: crash-soft, stroke: 0.5pt + crash)
  content((C, 0.28), t("reported as the client's own refusal · not sent", size: 4.7pt, fill: crash))
})
