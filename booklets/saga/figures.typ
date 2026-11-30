// ─────────────────────────────────────────────────────────────
//  Figures: every diagram and chart in the Saga booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local primitives ─────────────────────────────────────────

// A rounded box with one or two centred lines, coloured by state.
#let chip(name, pos, w, h, title, sub: none, state: "ok", size: 5.4pt, r: 0.08) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: r,
    fill: s.fill, stroke: stk(state), name: name)
  if sub == none {
    content(pos, tb(title, size: size, fill: s.text))
  } else {
    content((x, y + 0.1), tb(title, size: size, fill: s.text))
    content((x, y - 0.12), ti(sub, size: 4.8pt, fill: s.text))
  }
}

// A numbered gold step marker.
#let stepmark(n, pos, c: gold) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: c, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

#let dashed(c, w: 0.5pt) = (paint: c, thickness: w, dash: "dashed")
#let dotted(c, w: 0.5pt) = (paint: c, thickness: w, dash: "dotted")

// A state for fletcher diagrams: a pill with a title and an optional note.
#let st(name, sub: none, c: navy, w: 58pt) = box(width: w, inset: (y: 4.5pt), radius: 9pt,
  fill: c.transparentize(86%), stroke: 0.7pt + c,
  align(center, {
    set par(leading: 0.38em, justify: false)
    tb(name, size: 5.8pt, fill: c.darken(10%))
    if sub != none { linebreak(); ti(sub, size: 4.8pt) }
  }))
#let el(body, c: slate) = t(body, size: 4.9pt, fill: c)

// ═════════════════════════════════════════════════════════════
//  COVER ART: a dependency graph, one node unknown
// ═════════════════════════════════════════════════════════════
#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  for i in range(120) {
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let x = calc.rem(seed, 1520) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let y = calc.rem(seed, 1250) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let r = 0.12 + calc.rem(seed, 28) / 100
    circle((x, y), radius: r, fill: paper.transparentize(58% + calc.rem(i, 4) * 10%), stroke: none)
  }
  let glow(p, r, c) = {
    for k in range(4) {
      circle(p, radius: r + (4 - k) * 1.1, fill: c.transparentize(88% + k * 2%), stroke: none)
    }
  }
  let nodes = (
    (24, 70), (52, 92), (52, 48), (82, 104), (82, 70), (82, 36), (112, 70), (134, 70),
  )
  let edges = ((0, 1), (0, 2), (1, 3), (1, 4), (2, 4), (2, 5), (3, 6), (4, 6), (5, 6), (6, 7))
  let edge-st = 0.55pt + gold.lighten(20%).transparentize(30%)
  for (a, b) in edges {
    line(nodes.at(a), nodes.at(b), stroke: edge-st, mark: (end: "stealth", fill: gold.transparentize(30%), scale: 0.5))
  }
  for (i, p) in nodes.enumerate() {
    let c = if i == 5 { gold } else if i == 7 { heal.lighten(30%) } else { rgb("#9fb6d4") }
    glow(p, 2.2, c)
    circle(p, radius: 2.2, fill: c, stroke: none)
  }
  // the unknown node: a dashed halo and a question mark
  circle(nodes.at(5), radius: 5.2, stroke: (paint: gold, thickness: 0.6pt, dash: "dashed"))
  content((nodes.at(5).at(0), nodes.at(5).at(1) - 9), text(font: serif, size: 16pt, fill: gold, "?"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — Long-lived transactions
// ═════════════════════════════════════════════════════════════

#let fig-llt() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 2.3
  let x1 = 11.2
  let row(y, label, sub) = {
    content((x0 - 0.15, y + 0.08), tb(label), anchor: "east")
    content((x0 - 0.15, y - 0.15), ti(sub, size: 4.8pt), anchor: "east")
  }
  // Panel A: one long transaction
  content((0, 3.95), tb("A · One long-lived transaction holds every lock it took", size: 6pt, fill: crash), anchor: "west")
  row(3.35, "LLT", "reserves 3 seats")
  rect((x0, 3.17), (x1 - 0.6, 3.53), radius: 0.06, fill: crash-soft, stroke: 0.6pt + crash)
  for (i, x) in (x0 + 0.5, x0 + 3.2, x0 + 5.9).enumerate() {
    padlock((x, 3.35))
    content((x + 0.18, 3.35), t("seat " + str(i + 1), size: 4.8pt, fill: crash), anchor: "west")
  }
  content((x1 - 0.55, 3.35), tb("commit", size: 4.9pt, fill: crash), anchor: "west")
  row(2.7, "other T", "wants seat 1")
  rect((x0 + 0.9, 2.55), (x1 - 0.6, 2.85), radius: 0.06, fill: paper, stroke: dashed(slate))
  content(((x0 + x1) / 2, 2.7), ti("waits for the LLT to commit", size: 4.8pt), anchor: "center")
  // Panel B: a saga of short transactions
  content((0, 1.85), tb("B · A saga: each sub-transaction commits and releases its locks", size: 6pt, fill: heal), anchor: "west")
  row(1.25, "saga", "T1 · T2 · T3")
  for (i, (a, b)) in ((0, 1.2), (2.7, 3.9), (5.4, 6.6)).enumerate() {
    rect((x0 + a, 1.07), (x0 + b, 1.43), radius: 0.06, fill: heal-soft, stroke: 0.6pt + heal)
    content((x0 + (a + b) / 2, 1.25), tb("T" + str(i + 1), size: 5pt, fill: heal))
    if i < 2 {
      line((x0 + b + 0.05, 1.25), (x0 + b + 1.45, 1.25), stroke: dotted(heal), mark: arrow-mark(heal))
    }
  }
  content((x0 + 1.95, 1.48), ti("customer input", size: 4.8pt), anchor: "south")
  row(0.6, "other T", "wants seat 1")
  rect((x0 + 1.3, 0.45), (x0 + 2.4, 0.75), radius: 0.06, fill: navy-soft, stroke: 0.6pt + navy)
  content((x0 + 1.85, 0.6), tb("runs", size: 4.9pt, fill: navy))
  // time axis
  line((x0, 0.1), (x1, 0.1), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  content((x1, -0.05), ti("time · hours for an LLT", size: 4.8pt), anchor: "north-east")
})

#let fig-guarantee() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let box-at(x, y, label, state) = {
    chip(none, (x, y), 0.8, 0.42, label, state: state, size: 5.4pt)
  }
  let arrow(x, y, c) = line((x + 0.42, y), (x + 0.78, y), stroke: 0.55pt + c, mark: arrow-mark(c))
  // Row 1: success
  content((0, 2.35), tb("Either every step commits", size: 5.8pt, fill: heal), anchor: "west")
  let y = 1.85
  for (i, l) in ("T1", "T2", "T3", "T4").enumerate() {
    let x = 0.5 + i * 1.2
    box-at(x, y, l, "heal")
    if i < 3 { arrow(x, y, heal) }
  }
  content((5.25, y), ti("the preferable sequence", size: 5pt), anchor: "west")
  // Row 2: partial + compensation
  content((0, 1.05), tb("or a prefix commits and is compensated in reverse", size: 5.8pt, fill: crash), anchor: "west")
  let y2 = 0.5
  let seq = (("T1", "ok"), ("T2", "ok"), ("T3", "ok"), ("T4", "crash"), ("C3", "sup"), ("C2", "sup"), ("C1", "sup"))
  for (i, (l, s)) in seq.enumerate() {
    let x = 0.5 + i * 1.2
    box-at(x, y2, l, s)
    if i < 6 { arrow(x, y2, if i >= 3 { gold } else { slate }) }
  }
  content((4.1, y2 - 0.36), ti("T4 fails (or the saga aborts)", size: 4.8pt, fill: crash), anchor: "north")
  content((7.7, y2 - 0.36), ti("compensations, last first", size: 4.8pt, fill: gold.darken(15%)), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — Distributed transactions
// ═════════════════════════════════════════════════════════════

#let fig-2pc() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lanes = ((1.0, "Transaction manager", "coordinator"), (5.6, "Resource manager 1", "inventory DB"), (9.8, "Resource manager 2", "payments DB"))
  for (x, name, sub) in lanes {
    rect((x - 1.05, 4.2), (x + 1.05, 4.78), radius: 0.08, fill: navy-soft, stroke: 0.7pt + navy)
    content((x, 4.6), tb(name, size: 5pt, fill: navy))
    content((x, 4.36), ti(sub, size: 4.8pt, fill: navy))
  }
  line((1.0, 4.2), (1.0, 2.05), stroke: dashed(slate))
  line((5.6, 4.2), (5.6, 0.0), stroke: dashed(slate))
  line((9.8, 4.2), (9.8, 0.0), stroke: dashed(slate))
  // phase 1
  stepmark(1, (0.35, 3.75))
  line((1.05, 3.75), (5.55, 3.65), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((1.05, 3.75), (9.75, 3.55), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  content((3.3, 3.83), tm("Prepare", size: 5pt), anchor: "south")
  stepmark(2, (0.35, 2.95))
  line((5.55, 3.2), (1.05, 2.95), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  line((9.75, 3.05), (1.05, 2.8), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((7.6, 3.25), tm("Prepared", size: 5pt, fill: heal), anchor: "south")
  // locks held
  for x in (5.6, 9.8) {
    rect((x - 0.09, 3.3), (x + 0.09, 0.15), fill: crash-soft, stroke: 0.4pt + crash)
    padlock((x + 0.35, 2.4))
  }
  // crash
  content((1.0, 1.85), tb("×", size: 10pt, fill: crash))
  stepmark(3, (0.35, 1.85), c: crash)
  content((1.3, 1.95), t("the coordinator fails before", size: 5pt, fill: crash), anchor: "west")
  content((1.3, 1.72), t("sending Commit or Abort", size: 5pt, fill: crash), anchor: "west")
  // in doubt
  content((7.7, 1.15), tb("in doubt", size: 5.6pt, fill: crash))
  content((7.7, 0.88), ti("each RM voted yes and may not decide alone;", size: 4.8pt, fill: crash))
  content((7.7, 0.64), ti("its locks stay held until the coordinator returns", size: 4.8pt, fill: crash))
})

#let fig-pivot() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let steps = (
    ("validate", "compensable", "ok"),
    ("reserve stock", "compensable", "ok"),
    ("charge card", "pivot", "sup"),
    ("ship", "retryable", "heal"),
    ("email receipt", "retryable", "heal"),
  )
  for (i, (name, kind, s)) in steps.enumerate() {
    let x = 1.05 + i * 2.3
    chip(none, (x, 1.0), 1.85, 0.5, name, sub: kind, state: s, size: 5.2pt)
    if i < 4 { line((x + 0.95, 1.0), (x + 1.33, 1.0), stroke: 0.55pt + slate, mark: arrow-mark(slate)) }
  }
  // brackets
  line((0.15, 0.5), (0.15, 0.4), (4.25, 0.4), (4.25, 0.5), stroke: 0.6pt + navy)
  content((2.2, 0.32), ti("a failure here is undone by compensation", size: 4.8pt, fill: navy), anchor: "north")
  line((6.95, 0.5), (6.95, 0.4), (11.3, 0.4), (11.3, 0.5), stroke: 0.6pt + heal)
  content((9.1, 0.32), ti("a failure here is retried to completion", size: 4.8pt, fill: heal), anchor: "north")
  content((5.65, 1.55), tb("point of no return", size: 5pt, fill: gold.darken(15%)), anchor: "south")
  line((5.65, 1.55), (5.65, 1.27), stroke: 0.5pt + gold, mark: arrow-mark(gold))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Graphs and orchestration
// ═════════════════════════════════════════════════════════════

#let fig-choreo() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // Choreography: a ring of services passing events
  content((2.6, 3.95), tb("Choreography", size: 6.2pt, fill: navy))
  content((2.6, 3.65), ti("each service reacts to the last one's event", size: 4.8pt))
  let ring = ((1.0, 2.6, "Orders"), (4.2, 2.6, "Stock"), (4.2, 0.7, "Payments"), (1.0, 0.7, "Shipping"))
  for (x, y, n) in ring { chip(none, (x, y), 1.5, 0.46, n, state: "ok") }
  let ev(a, b, label, pos, anchor) = {
    line(a, b, stroke: 0.6pt + gold, mark: arrow-mark(gold))
    content(pos, tm(label, size: 4.8pt, fill: gold.darken(15%)), anchor: anchor)
  }
  ev((1.78, 2.6), (3.42, 2.6), "OrderPlaced", (2.6, 2.7), "south")
  ev((4.2, 2.35), (4.2, 0.95), "StockReserved", (4.3, 1.65), "west")
  ev((3.42, 0.7), (1.78, 0.7), "PaymentTaken", (2.6, 0.6), "north")
  line((1.0, 0.95), (1.0, 2.35), stroke: dashed(crash), mark: arrow-mark(crash))
  content((0.9, 1.65), tm("PaymentFailed?", size: 4.8pt, fill: crash), anchor: "east")
  content((2.6, 0.05), ti("the flow exists only as subscriptions", size: 4.8pt, fill: slate))

  line((5.85, 0.0), (5.85, 4.0), stroke: dotted(mist.darken(15%)))

  // Orchestration: a hub
  content((8.8, 3.95), tb("Orchestration", size: 6.2pt, fill: navy))
  content((8.8, 3.65), ti("one coordinator tells each participant what to do", size: 4.8pt))
  chip(none, (8.8, 2.55), 2.0, 0.55, "Coordinator", sub: "holds the workflow", state: "sup")
  let spokes = ((6.9, 0.8, "Stock"), (8.8, 0.8, "Payments"), (10.7, 0.8, "Shipping"))
  for (x, y, n) in spokes {
    chip(none, (x, y), 1.45, 0.46, n, state: "ok")
    line((8.8 + (x - 8.8) * 0.35, 2.27), (x, 1.05), stroke: 0.6pt + navy, mark: arrow-mark(navy))
    line((x + 0.15, 1.05), (8.8 + (x - 8.8) * 0.35 + 0.15, 2.27), stroke: dashed(heal), mark: arrow-mark(heal))
  }
  content((8.8, 0.05), ti("commands down, results back; the flow is one program", size: 4.8pt, fill: slate))
})

#let fig-diamond() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let port(pos, ty) = {
    let (x, y) = pos
    let w = 0.09 * ty.len() / 2 + 0.12
    rect((x - w, y - 0.13), (x + w, y + 0.13), radius: 0.13, fill: gold-soft, stroke: 0.5pt + gold)
    content(pos, tm(ty, size: 4.8pt, fill: gold.darken(25%)))
  }
  chip("in", (0.7, 1.5), 1.2, 0.46, "input", sub: "Order", state: "ghost")
  chip("load", (3.0, 1.5), 1.4, 0.5, "load_order", state: "ok")
  chip("res", (6.2, 2.85), 1.75, 0.5, "reserve_inventory", state: "ok")
  chip("pay", (6.2, 0.15), 1.75, 0.5, "charge_payment", state: "ok")
  chip("both", (9.2, 1.5), 1.2, 0.46, "both", sub: "no new node", state: "ghost")
  chip("out", (10.9, 1.5), 1.0, 0.46, "output", state: "heal")
  line((1.32, 1.5), (2.28, 1.5), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((3.72, 1.65), (5.3, 2.8), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((3.72, 1.35), (5.3, 0.2), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((7.1, 2.8), (8.58, 1.65), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((7.1, 0.2), (8.58, 1.35), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((9.82, 1.5), (10.38, 1.5), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  port((1.8, 1.82), "Port(Order)")
  port((4.5, 2.22), "Port(Loaded)")
  port((4.5, 0.78), "Port(Loaded)")
  port((7.84, 2.22), "Port(Hold)")
  port((7.84, 0.78), "Port(Receipt)")
  port((9.75, 0.6), "Port(#(Hold, Receipt))")
  content((3.0, 1.12), ti("runs once,", size: 4.8pt), anchor: "north")
  content((3.0, 0.9), ti("read twice", size: 4.8pt), anchor: "north")
  content((6.2, 1.62), ti("independent:", size: 4.8pt, fill: navy))
  content((6.2, 1.4), ti("may run in parallel", size: 4.8pt, fill: navy))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Compensation, undo, retry
// ═════════════════════════════════════════════════════════════

#let fig-siblings() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 1.8
  let sx = 0.0205
  let X(ms) = x0 + ms * sx
  let bar(a, b, y, st) = {
    let s = S(st)
    rect((X(a), y - 0.12), (calc.max(X(b), X(a) + 0.12), y + 0.12), radius: 0.04, fill: s.fill, stroke: 0.5pt + s.stroke)
  }
  let undo(a, y, label) = {
    rect((X(a), y - 0.11), (X(a + 45), y + 0.11), radius: 0.04, fill: gold-soft, stroke: 0.5pt + gold)
    content(((X(a) + X(a + 45)) / 2, y), t(label, size: 4.8pt, fill: gold.darken(25%)))
  }
  let rows(y0) = {
    for (i, n) in ("slow", "fast_fail", "quick").enumerate() {
      content((x0 - 0.1, y0 - i * 0.38), tm(n, size: 4.9pt), anchor: "east")
    }
    bar(0, 300, y0, "ok")
    bar(0, 20, y0 - 0.38, "crash")
    bar(0, 10, y0 - 0.76, "ok")
  }
  let retline(ms, y0, label, c) = {
    line((X(ms), y0 + 0.3), (X(ms), y0 - 0.95), stroke: dashed(c, w: 0.7pt))
    content((X(ms) + 0.05, y0 + 0.3), t(label, size: 4.8pt, fill: c), anchor: "west")
  }
  // Reactor
  content((0, 3.15), tb("Reactor 1.0.6 · returns at the first failure", size: 5.8pt, fill: slate), anchor: "west")
  rows(2.6)
  undo(25, 2.6 - 0.76, "undo quick")
  retline(75, 2.6, "run returns", slate)
  content((X(300) + 0.1, 2.6), t("completes after return: never undone", size: 4.8pt, fill: crash), anchor: "west")
  // Saga
  content((0, 1.4), tb("Saga · settles active siblings, then undoes newest first", size: 5.8pt, fill: navy), anchor: "west")
  rows(0.85)
  undo(305, 0.85, "undo slow")
  undo(355, 0.85 - 0.76, "undo quick")
  retline(405, 0.85, "run returns", navy)
  line((x0, -0.3), (X(450), -0.3), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  for ms in (0, 100, 200, 300, 400) {
    line((X(ms), -0.3), (X(ms), -0.37), stroke: 0.5pt + slate)
    content((X(ms), -0.43), t(str(ms) + " ms", size: 4.8pt, fill: slate), anchor: "north")
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Unknown effects
// ═════════════════════════════════════════════════════════════

#let fig-uncertain() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lanes = ((1.0, "Step attempt", "saga worker"), (5.5, "Network", ""), (9.8, "Payment provider", "owns the truth"))
  for (x, name, sub) in lanes {
    if sub == "" {
      content((x, 4.45), tb(name, size: 5.2pt, fill: slate))
    } else {
      rect((x - 0.95, 4.2), (x + 0.95, 4.75), radius: 0.08, fill: navy-soft, stroke: 0.7pt + navy)
      content((x, 4.57), tb(name, size: 5.2pt, fill: navy))
      content((x, 4.34), ti(sub, size: 4.8pt, fill: navy))
    }
  }
  line((1.0, 4.2), (1.0, 0.2), stroke: dashed(slate))
  line((9.8, 4.2), (9.8, 0.2), stroke: dashed(slate))
  // request
  line((1.05, 3.75), (9.75, 3.35), stroke: 0.7pt + navy, mark: arrow-mark(navy))
  envelope((3.2, 3.87))
  content((5.5, 3.72), tm("POST /charges  Idempotency-Key: k", size: 4.9pt), anchor: "south")
  // provider applies
  rect((9.62, 3.25), (9.98, 2.75), fill: heal, stroke: none)
  content((10.1, 3.0), t("charge applied", size: 4.9pt, fill: heal), anchor: "west")
  // response lost
  line((9.75, 2.6), (6.0, 2.35), stroke: 0.7pt + heal, mark: none)
  content((5.85, 2.35), tb("×", size: 9pt, fill: crash))
  content((7.7, 2.6), t("response lost", size: 4.9pt, fill: crash), anchor: "south")
  // timeout at caller
  rect((0.9, 1.95), (1.1, 1.55), fill: crash, stroke: none)
  content((1.25, 1.75), t("timeout", size: 4.9pt, fill: crash), anchor: "west")
  // three worlds
  content((5.4, 1.2), tb("What the caller can see is the same in three different worlds", size: 5.4pt, fill: ink))
  let worlds = (("request never arrived", "NotSent", "ok"), ("applied, reply lost", "Completed", "heal"), ("still in flight", "MaybeSent", "sup"))
  for (i, (w, e, s)) in worlds.enumerate() {
    let x = 2.0 + i * 3.4
    chip(none, (x, 0.55), 2.9, 0.55, w, sub: "a resolver would say " + e, state: s, size: 5pt)
  }
})

#let fig-unknown-rule() = {
  let q(body) = box(width: 104pt, inset: (x: 6pt, y: 4.5pt), radius: 3pt, fill: paper, stroke: 0.7pt + navy,
    align(center, { set par(justify: false, leading: 0.42em); t(body, size: 5.5pt, fill: navy) }))
  let r(name, sub, c) = box(width: 96pt, inset: (x: 6pt, y: 4pt), radius: 8pt, fill: c.transparentize(85%), stroke: 0.7pt + c,
    align(center, { set par(justify: false, leading: 0.42em); tb(name, size: 5.6pt, fill: c.darken(10%)); linebreak(); ti(sub, size: 4.8pt) }))
  let yes = el("yes", c: heal)
  let no = el("no", c: crash)
  diagram(
    spacing: (26pt, 20pt),
    node-inset: 0pt,
    edge-stroke: 0.6pt + slate,
    node((0, 0), q[Did the attempt crash, time out, or\ return an error `unknown_when` names?], name: <q0>),
    node((1.3, 0), r("Known failure", "no decider: Failed + rollback", navy), name: <known>),
    node((0, 1), q[Did a `compensate` decider\ return a decision?], name: <q1>),
    node((1.3, 1), q[A `Retry` or `RetryAfter` that cannot run:\ budget spent, or settling begun?], name: <qb>),
    node((1.3, 2), r("Retry refused", "settling: superseded · spent after a known failure: Failed", navy), name: <lim>),
    node((2.4, 2), r("Decision applies", "Abort rolls back · Hold holds", gold), name: <dec>),
    node((0, 2), q[Which `on_unknown` policy\ does the step carry?], name: <q2>),
    node((-0.7, 3), r("Reconcile (default)", "Unresolved · nothing undone", crash), name: <rec>),
    node((0.7, 3), r("RollBack", "Failed · known steps undone", heal), name: <rb>),
    edge(<q0>, <known>, "-|>", label: no, label-side: left),
    edge(<q0>, <q1>, "-|>", label: yes, label-side: right),
    edge(<known>, <q1>, "-|>", label: el("decider"), label-side: right, label-pos: 0.45),
    edge(<q1>, <qb>, "-|>", label: yes, label-side: left),
    edge(<qb>, <dec>, "-|>", label: no, label-side: left),
    edge(<qb>, <lim>, "-|>", label: yes, label-side: right),
    edge(<lim>, <q2>, "-|>", label: el("unknown, spent"), label-side: left),
    edge(<q1>, <q2>, "-|>", label: no, label-side: right),
    edge(<q2>, <rec>, "-|>"),
    edge(<q2>, <rb>, "-|>"),
  )
}

#let fig-outcome() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let rows = (
    ("Completed", "output", "every action returned a result", "heal"),
    ("CompletedWithUnknownEffects", "output + unknown effects", "output reached; an earlier action may have acted", "sup"),
    ("Failed", "cause + settlement", "stopped; rollback attempted; inspect settlement", "ok"),
    ("Cancelled", "reason + settlement", "stopped by request or owner exit", "ok"),
    ("Unresolved", "step + failure + settlement", "held; nothing undone", "crash"),
  )
  for (i, (name, payload, meaning, s)) in rows.enumerate() {
    let y = 2.6 - i * 0.62
    chip(none, (2.05, y), 3.9, 0.46, name, state: s, size: 5.4pt)
    content((4.25, y + 0.09), tm(payload, size: 4.9pt, fill: navy), anchor: "west")
    content((4.25, y - 0.14), ti(meaning, size: 4.8pt), anchor: "west")
  }
  // brace for 'classify definite'
  line((10.0, 2.85), (10.15, 2.85), (10.15, 2.35), (10.0, 2.35), stroke: 0.5pt + heal)
  content((10.25, 2.6), t("Ok(output)", size: 4.9pt, fill: heal), anchor: "west")
  line((10.0, 2.2), (10.15, 2.2), (10.15, -0.05), (10.0, -0.05), stroke: 0.5pt + slate)
  content((10.25, 1.2), t("Definitely or", size: 4.9pt, fill: slate), anchor: "west")
  content((10.25, 0.97), t("Unknown, by", size: 4.9pt, fill: slate), anchor: "west")
  content((10.25, 0.74), t("the evidence", size: 4.9pt, fill: slate), anchor: "west")
  content((10.12, 3.15), tb("outcome.classify", size: 4.9pt, fill: navy), anchor: "center")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Durable execution
// ═════════════════════════════════════════════════════════════

#let fig-replay-vs-records() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // Left: event history + replay
  content((2.65, 4.0), tb("Event history and replay", size: 6pt, fill: navy))
  content((2.65, 3.72), ti("Temporal · Durable Functions", size: 4.8pt))
  let evs = ("WorkflowStarted", "ActivityScheduled", "ActivityCompleted", "ActivityScheduled", "ActivityCompleted", "…")
  for (i, e) in evs.enumerate() {
    let y = 3.3 - i * 0.36
    rect((0.25, y - 0.14), (2.55, y + 0.14), radius: 0.04, fill: navy-soft, stroke: 0.4pt + navy)
    content((1.4, y), tm(e, size: 4.8pt))
  }
  content((1.4, 1.0), ti("append-only log", size: 4.8pt), anchor: "north")
  rect((3.25, 1.6), (5.15, 3.45), radius: 0.08, fill: codebg, stroke: 0.6pt + gold)
  content((4.2, 3.25), tb("workflow code", size: 5pt, fill: gold.darken(20%)))
  for i in range(5) {
    rect((3.45, 2.9 - i * 0.24), (3.45 + 1.0 + calc.rem(i * 3, 4) * 0.15, 2.98 - i * 0.24), radius: 0.03, fill: navy.lighten(40%), stroke: none)
  }
  line((2.6, 2.4), (3.2, 2.4), stroke: 0.6pt + gold, mark: arrow-mark(gold))
  content((4.2, 1.45), t("re-executed from the top;", size: 4.8pt, fill: crash), anchor: "north")
  content((4.2, 1.22), t("must be deterministic", size: 4.8pt, fill: crash), anchor: "north")

  line((5.75, 0.6), (5.75, 4.1), stroke: dotted(mist.darken(15%)))

  // Right: a snapshot of progress
  content((8.75, 4.0), tb("Snapshot of progress", size: 6pt, fill: heal))
  content((8.75, 3.72), ti("Saga", size: 4.8pt))
  let recs = (("the input", "saved once", "ghost"), ("completed steps", "with their outputs", "heal"),
    ("undo journal", "completion order", "sup"), ("admitted actions", "no result yet", "crash"))
  for (i, (n, d, s)) in recs.enumerate() {
    let y = 3.25 - i * 0.48
    let c = S(s)
    rect((6.3, y - 0.18), (11.2, y + 0.18), radius: 0.05, fill: c.fill, stroke: stk(s, w: 0.4pt))
    content((6.45, y), tb(n, size: 5pt, fill: c.text), anchor: "west")
    content((8.4, y), ti(d, size: 4.8pt), anchor: "west")
  }
  content((8.75, 1.15), t("restored as state: completed steps never run again;", size: 4.8pt, fill: heal), anchor: "north")
  content((8.75, 0.92), t("admitted actions go to a resolver for evidence", size: 4.8pt, fill: heal), anchor: "north")
})

#let fig-commit-permission() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let L = (0.7, 3.1, 5.5, 7.9)
  let lanes = ((L.at(0), "Coordinator"), (L.at(1), "Storage"), (L.at(2), "Step"), (L.at(3), "Provider"))
  for (x, n) in lanes {
    chip(none, (x, 5.2), 1.4, 0.42, n, state: if n == "Storage" { "sup" } else { "ok" })
    line((x, 4.99), (x, 0.2), stroke: dashed(slate))
  }
  let msg(y, a, b, label, c: navy, dash: false) = {
    let (xa, xb) = (L.at(a), L.at(b))
    let d = if xb > xa { 0.05 } else { -0.05 }
    line((xa + d, y), (xb - d, y), stroke: if dash { dashed(c, w: 0.6pt) } else { 0.6pt + c }, mark: arrow-mark(c))
    content(((xa + xb) / 2, y + 0.04), t(label, size: 4.8pt, fill: c), anchor: "south")
  }
  msg(4.65, 0, 1, "commit: attempt admitted")
  msg(4.2, 0, 2, "prepare the input")
  msg(3.8, 2, 0, "input, encoded", dash: true)
  msg(3.35, 0, 1, "commit: input saved")
  msg(2.9, 0, 2, "effect permission", c: heal)
  msg(2.45, 2, 3, "call with the stable key", c: heal)
  msg(2.0, 3, 2, "result", c: heal, dash: true)
  msg(1.55, 2, 0, "result", c: heal, dash: true)
  msg(1.1, 0, 1, "commit: outcome")
  let zone(y1, y2, l1, l2, c) = {
    rect((9.0, y2), (9.15, y1), fill: c.transparentize(55%), stroke: none)
    content((9.3, (y1 + y2) / 2 + 0.11), t(l1, size: 4.8pt, fill: c), anchor: "west")
    content((9.3, (y1 + y2) / 2 - 0.11), t(l2, size: 4.8pt, fill: c), anchor: "west")
  }
  zone(4.6, 3.4, "lost here:", "prepare again", heal)
  zone(3.3, 1.2, "lost here:", "ask for evidence", crash)
  zone(1.05, 0.3, "saved:", "reuse the output", heal)
})

#let fig-fencing() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 1.9
  content((x0 - 0.1, 2.5), tb("runner A", size: 5.2pt), anchor: "east")
  content((x0 - 0.1, 1.6), tb("runner B", size: 5.2pt), anchor: "east")
  content((x0 - 0.1, 0.7), tb("storage", size: 5.2pt, fill: gold.darken(20%)), anchor: "east")
  rect((x0, 2.38), (x0 + 1.7, 2.62), radius: 0.04, fill: navy-soft, stroke: 0.5pt + navy)
  content((x0 + 0.85, 2.5), t("claim · gen 1", size: 4.8pt, fill: navy))
  rect((x0 + 1.7, 2.38), (x0 + 5.5, 2.62), radius: 0.04, fill: paper, stroke: dashed(slate))
  content((x0 + 2.65, 2.5), ti("paused (GC, partition)", size: 4.8pt))
  line((x0 + 1.2, 2.64), (x0 + 1.2, 3.2), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  content((x0 + 1.1, 3.12), t("external call, already sent", size: 4.8pt, fill: crash), anchor: "east")
  line((x0 + 3.65, 2.95), (x0 + 3.65, 0.45), stroke: dashed(gold, w: 0.7pt))
  content((x0 + 3.65, 3.0), t("lease expires", size: 4.8pt, fill: gold.darken(20%)), anchor: "south")
  rect((x0 + 3.85, 1.48), (x0 + 6.9, 1.72), radius: 0.04, fill: heal-soft, stroke: 0.5pt + heal)
  content((x0 + 5.6, 1.6), t("claim · gen 2 · commits", size: 4.8pt, fill: heal))
  line((x0 + 4.4, 1.48), (x0 + 4.4, 0.87), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  line((x0 + 5.75, 2.62), (x0 + 5.75, 2.9), (x0 + 7.4, 2.9), (x0 + 7.4, 0.87), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  content((x0 + 5.85, 3.0), t("A wakes, commits with gen 1", size: 4.8pt, fill: crash), anchor: "south-west")
  rect((x0, 0.55), (x0 + 9.0, 0.85), radius: 0.04, fill: gold-soft, stroke: 0.5pt + gold)
  content((x0 + 4.4, 0.7), tb("✓", size: 6pt, fill: heal))
  content((x0 + 7.4, 0.7), tb("StaleOwner", size: 4.9pt, fill: crash))
  content((x0 + 4.5, 0.15), ti("fencing protects saved progress; it cannot recall the call runner A already made", size: 4.8pt, fill: crash))
})

#let fig-deploy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // request path
  chip(none, (1.0, 3.6), 1.6, 0.55, "HTTP API", sub: "accepts the order", state: "ok", size: 5.2pt)
  chip(none, (1.0, 2.2), 1.6, 0.55, "Application DB", sub: "order row + job", state: "ghost", size: 5.2pt)
  chip(none, (3.6, 2.2), 1.7, 0.55, "Job queue", sub: "wakes and retries", state: "sup", size: 5.2pt)
  chip(none, (6.2, 2.2), 1.9, 0.62, "Worker", sub: "drives the saga by id", state: "ok", size: 5.2pt)
  chip(none, (6.2, 0.6), 1.9, 0.55, "Checkpoint store", sub: "progress + claims", state: "heal", size: 5.2pt)
  line((1.0, 3.32), (1.0, 2.48), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  content((1.1, 2.9), t("one transaction:", size: 4.8pt, fill: navy), anchor: "west")
  content((1.1, 2.7), t("order + job", size: 4.8pt, fill: navy), anchor: "west")
  line((1.8, 2.2), (2.75, 2.2), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((4.45, 2.2), (5.25, 2.2), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((6.2, 1.89), (6.2, 0.88), stroke: 0.6pt + heal, mark: (start: "stealth", end: "stealth", fill: heal, scale: 0.5))
  content((6.3, 1.4), t("checkpoint", size: 4.8pt, fill: heal), anchor: "west")
  // providers
  let ps = (("Inventory", "reserve · release", 3.4), ("Payments", "charge · refund, keyed", 2.2), ("Shipping", "book courier", 1.0))
  for (n, d, y) in ps {
    chip(none, (10.1, y), 2.0, 0.55, n, sub: d, state: "ok", size: 5.2pt)
    line((7.18, 2.2), (9.05, y), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  }
  content((7.6, 3.55), t("steps call services", size: 4.8pt, fill: navy))
  // operator
  chip(none, (3.6, 0.6), 1.9, 0.55, "Reconciliation", sub: "operator or job", state: "crash", size: 5.2pt)
  line((5.22, 0.6), (4.58, 0.6), stroke: dashed(crash), mark: arrow-mark(crash))
  content((4.9, 0.12), t("lists suspended", size: 4.8pt, fill: crash), anchor: "north")
  line((3.6, 0.88), (3.6, 1.9), stroke: dashed(crash), mark: arrow-mark(crash))
  content((3.5, 1.4), t("re-drive", size: 4.8pt, fill: crash), anchor: "east")
})

#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
