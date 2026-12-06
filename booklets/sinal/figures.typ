// ─────────────────────────────────────────────────────────────
//  Figures: every diagram and chart in the Sinal booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local drawing primitives ─────────────────────────────────

// A labelled rectangle from corner a to corner b
#let bx(a, b, body, state: "ok", r: 0.07, w: 0.7pt, name: none) = {
  import cetz.draw: *
  let s = S(state)
  rect(a, b, radius: r, fill: s.fill, stroke: stk(state, w: w), name: name)
  if body != none {
    content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), body)
  }
}

// An arrow from a to b
#let arr(a, b, c: slate, w: 0.6pt, dash: none) = cetz.draw.line(a, b,
  stroke: (paint: c, thickness: w, dash: dash), mark: arrow-mark(c))

// A numbered gold step marker
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 5pt, fill: paper))
}

// A sequence-diagram participant: header box and dashed lifeline
#let lane(x, top, bottom, name, sub: none, state: "ok", w: 1.9) = {
  import cetz.draw: *
  let s = S(state)
  rect((x - w / 2, top - 0.5), (x + w / 2, top), radius: 0.08, fill: s.fill, stroke: 0.7pt + s.stroke)
  if sub == none {
    content((x, top - 0.25), tb(name, fill: s.text))
  } else {
    content((x, top - 0.16), tb(name, fill: s.text))
    content((x, top - 0.36), t(sub, size: 4.8pt, fill: s.text))
  }
  line((x, top - 0.5), (x, bottom), stroke: (paint: slate.lighten(20%), thickness: 0.5pt, dash: "dashed"))
}

// A message between lanes, with its label above the arrow
#let pb(body) = box(fill: paper, inset: (x: 1.5pt, y: 0.6pt), body)
#let msg(x1, x2, y, label, c: navy, dash: none, below: none, at: 0.5) = {
  import cetz.draw: *
  line((x1, y), (x2, y), stroke: (paint: c, thickness: 0.65pt, dash: dash), mark: arrow-mark(c))
  let mx = x1 + (x2 - x1) * at
  if label != none { content((mx, y + 0.05), pb(label), anchor: "south") }
  if below != none { content((mx, y - 0.05), pb(below), anchor: "north") }
}

#let cross(pos, c: crash, size: 9pt) = cetz.draw.content(pos, tb("×", size: size, fill: c))

// Panel title for multi-panel figures
#let ptitle(pos, body, c: navy) = cetz.draw.content(pos, tb(body, size: 6.2pt, fill: c))

// ═════════════════════════════════════════════════════════════
//  COVER ART: a signal passing a row of listeners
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
    let r = 0.12 + calc.rem(seed, 30) / 100
    circle((x, y), radius: r, fill: paper.transparentize(60% + calc.rem(i, 4) * 9%), stroke: none)
  }
  // concentric wavefronts from an emitter
  let src = (30, 70)
  for k in range(1, 9) {
    arc(src, start: -55deg, stop: 55deg, radius: k * 11, anchor: "origin",
      stroke: (paint: gold.transparentize(25% + k * 8%), thickness: 0.9pt))
  }
  for k in range(4) {
    circle(src, radius: 3.4 + (4 - k) * 1.2, fill: gold.transparentize(86% + k * 3%), stroke: none)
  }
  circle(src, radius: 3.4, fill: gold, stroke: none)
  // listeners: four handled, one shed
  let ys = (112, 91, 70, 49, 28)
  for (i, y) in ys.enumerate() {
    let x = 118 + calc.rem(i * 7, 5) * 2
    let shed = i == 3
    let c = if shed { crash.lighten(10%) } else { rgb("#9fb6d4") }
    for k in range(3) { circle((x, y), radius: 2.2 + (3 - k) * 1.1, fill: c.transparentize(88% + k * 3%), stroke: none) }
    circle((x, y), radius: 2.2, fill: c, stroke: none)
    line((x - 9, y), (x - 3.2, y), stroke: (paint: if shed { crash.lighten(20%) } else { rgb("#9fb6d4") }, thickness: 0.6pt, dash: if shed { "dotted" } else { none }))
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — What telemetry is
// ═════════════════════════════════════════════════════════════

#let fig-signals() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the occurrence
  rect((0, 0.25), (3.5, 3.75), radius: 0.1, fill: paper, stroke: 0.7pt + navy)
  rect((0, 3.3), (3.5, 3.75), radius: (north: 0.1), fill: navy, stroke: none)
  content((1.75, 3.52), tb("One occurrence", fill: paper))
  content((0.18, 3.0), t("name", size: 5pt, fill: slate), anchor: "west")
  content((0.18, 2.72), tm("[http, server, request]"), anchor: "west")
  content((0.18, 2.3), t("measurements", size: 5pt, fill: slate), anchor: "west")
  content((0.18, 2.02), tm("duration_ms: 42"), anchor: "west")
  content((0.18, 1.6), t("metadata", size: 5pt, fill: slate), anchor: "west")
  content((0.18, 1.32), tm("method: get"), anchor: "west")
  content((0.18, 1.06), tm("route: \"/users\""), anchor: "west")
  content((0.18, 0.8), tm("status: 200"), anchor: "west")
  content((1.75, 0.45), ti("a fact, not yet interpreted"))
  // fan out to handlers
  for y in (3.2, 2.0, 0.8) { arr((3.6, 2.0), (4.75, y), c: gold) }
  content((4.1, 2.95), t("handlers", size: 4.8pt, fill: gold), anchor: "south")
  // log
  content((4.85, 3.2), tb("Log", fill: navy), anchor: "west")
  rect((5.75, 2.98), (11.2, 3.42), radius: 0.05, fill: codebg, stroke: 0.4pt + mist.darken(15%))
  content((5.88, 3.2), tm("12:00:01.032 GET /users status=200 in 42 ms", size: 4.9pt, fill: ink), anchor: "west")
  content((5.8, 2.75), ti("a line of text, kept whole and read or searched later"), anchor: "west")
  // metric
  content((4.85, 2.0), tb("Metric", fill: navy), anchor: "west")
  let hs = (0.18, 0.42, 0.62, 0.34, 0.16, 0.08)
  let labels = ("10", "25", "50", "100", "250", "∞")
  for (i, h) in hs.enumerate() {
    let x = 5.85 + i * 0.55
    let c = if i == 2 { gold } else { navy.lighten(35%) }
    rect((x, 1.55), (x + 0.36, 1.55 + h), fill: c, stroke: none)
    content((x + 0.18, 1.48), t("≤" + labels.at(i), size: 4.8pt, fill: slate), anchor: "north")
  }
  content((7.13, 2.25), tb("+1", size: 5pt, fill: gold), anchor: "south")
  content((9.35, 2.12), ti("an aggregate: one bucket"), anchor: "west")
  content((9.35, 1.88), ti("count grows by one, and the"), anchor: "west")
  content((9.35, 1.64), ti("occurrence itself is gone"), anchor: "west")
  // trace
  content((4.85, 0.8), tb("Trace", fill: navy), anchor: "west")
  rect((5.85, 0.88), (11.0, 1.12), radius: 0.04, fill: navy-soft, stroke: 0.5pt + navy)
  content((6.0, 1.0), t("GET /users · 42 ms", size: 4.9pt, fill: navy), anchor: "west")
  rect((6.6, 0.55), (8.9, 0.79), radius: 0.04, fill: heal-soft, stroke: 0.5pt + heal)
  content((6.72, 0.67), t("db query", size: 4.9pt, fill: heal), anchor: "west")
  rect((9.1, 0.55), (10.6, 0.79), radius: 0.04, fill: heal-soft, stroke: 0.5pt + heal)
  content((9.22, 0.67), t("render", size: 4.9pt, fill: heal), anchor: "west")
  content((5.8, 0.3), ti("a timed node in a tree of spans that share one trace"), anchor: "west")
})

#let fig-layers() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let stages = (
    ("Instrument", "emit in producer code", "ok"),
    ("Dispatch", "select handlers, route", "ok"),
    ("Handle", "decode, run callbacks", "ok"),
    ("Aggregate", "histograms, sampling", "ghost"),
    ("Export", "to a backend", "ghost"),
  )
  for (i, (name, sub, st)) in stages.enumerate() {
    let x = i * 2.3
    bx((x, 0.6), (x + 1.95, 1.4), none, state: st)
    content((x + 0.975, 1.12), tb(name, fill: S(st).text))
    content((x + 0.975, 0.86), t(sub, size: 4.8pt, fill: S(st).text))
    if i < 4 { arr((x + 1.98, 1.0), (x + 2.27, 1.0)) }
  }
  // brackets
  let br(x1, x2, y, c, label, dash: none) = {
    line((x1, y - 0.12), (x1, y), (x2, y), (x2, y - 0.12), stroke: (paint: c, thickness: 0.7pt, dash: dash))
    content(((x1 + x2) / 2, y + 0.08), tb(label, fill: c), anchor: "south")
  }
  br(0, 6.55, 1.75, heal, "Sinal: typed events, the shared registry, routes and forwarders")
  br(6.9, 11.15, 1.75, slate, "adapters and applications", dash: "dashed")
  
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — The native registry
// ═════════════════════════════════════════════════════════════

#let fig-anatomy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((5.6, 3.55), tm("telemetry:execute(Name, Measurements, Metadata)", size: 5.6pt, fill: ink))
  let part(x1, x2, title, lines, note1, note2, c) = {
    rect((x1, 1.75), (x2, 3.15), radius: 0.08, fill: c.lighten(85%), stroke: 0.7pt + c)
    content(((x1 + x2) / 2, 2.92), tb(title, fill: c))
    for (k, l) in lines.enumerate() {
      content((x1 + 0.15, 2.58 - k * 0.27), tm(l, size: 5pt, fill: ink), anchor: "west")
    }
    content(((x1 + x2) / 2, 1.55), ti(note1), anchor: "north")
    content(((x1 + x2) / 2, 1.3), ti(note2), anchor: "north")
    arr(((x1 + x2) / 2, 3.38), ((x1 + x2) / 2, 3.18), c: c)
  }
  part(0, 3.3, "Name", ("[http, server, request]",), "a list of atoms; handlers", "are selected by exact name", navy)
  part(3.6, 6.9, "Measurements", ("#{duration => 42,", "  bytes => 512}"), "a map of numbers", "to aggregate", heal)
  part(7.2, 11.2, "Metadata", ("#{route => <<\"/users\">>,", "  status => 200}"), "a map of context to group", "or filter by", gold)
  // handler signature
  rect((1.6, 0.0), (9.6, 0.55), radius: 0.08, fill: navy-soft, stroke: 0.7pt + navy)
  content((5.6, 0.275), tm("handle(Name, Measurements, Metadata, Config)", size: 5.4pt))
  for x in (1.65, 5.25, 9.2) { arr((x, 0.95), (x, 0.6), c: slate) }
  content((10.0, 0.275), ti("Config is fixed at attach"), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Typed events
// ═════════════════════════════════════════════════════════════

#let fig-codec() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // Gleam value
  rect((0, 1.6), (3.9, 3.6), radius: 0.1, fill: heal-soft.lighten(40%), stroke: 0.7pt + heal)
  content((1.95, 3.38), tb("Gleam value", fill: heal))
  for (k, l) in ("HttpMetadata(", "  method: Get,", "  route: \"/users\",", "  status: 200,", ")").enumerate() {
    content((0.2, 3.05 - k * 0.27), tm(l, fill: ink), anchor: "west")
  }
  // native map
  rect((7.3, 1.6), (11.2, 3.6), radius: 0.1, fill: navy-soft.lighten(30%), stroke: 0.7pt + navy)
  content((9.25, 3.38), tb("Native map", fill: navy))
  for (k, l) in ("#{method => <<\"get\">>,", "  route => <<\"/users\">>,", "  status => 200}").enumerate() {
    content((7.45, 3.05 - k * 0.27), tm(l, fill: ink), anchor: "west")
  }
  // encode / decode
  arr((4.0, 3.0), (7.2, 3.0), c: heal, w: 0.8pt)
  content((5.6, 3.08), tb("encode", fill: heal), anchor: "south")
  content((5.6, 2.92), t("getters and encoders, in the producer", size: 4.8pt, fill: heal), anchor: "north")
  arr((7.2, 2.0), (4.0, 2.0), c: navy, w: 0.8pt)
  content((5.6, 2.08), tb("decode", fill: navy), anchor: "south")
  content((5.6, 1.92), tm("Result(HttpMetadata, FieldError)", size: 4.9pt), anchor: "north")
  // native readers and foreign producers
  rect((7.3, 0.35), (11.2, 1.05), radius: 0.08, fill: paper, stroke: 0.6pt + slate)
  content((9.25, 0.85), tb("Elixir or Erlang handler"))
  content((9.25, 0.56), t("reads the same map; no Gleam types", size: 4.8pt, fill: slate))
  arr((9.25, 1.55), (9.25, 1.1), c: slate)
  // foreign occurrence failing to decode
  rect((0, 0.35), (3.9, 1.05), radius: 0.08, fill: crash-soft.lighten(30%), stroke: 0.6pt + crash)
  content((1.95, 0.85), tm("InvalidField(\"status\", …)", fill: crash))
  content((1.95, 0.56), t("a foreign map sent status as a string", size: 4.8pt, fill: crash))
  arr((7.2, 0.7), (4.0, 0.7), c: crash, dash: "dashed")
  content((5.6, 0.78), tm("#{status => <<\"200\">>}", size: 4.9pt, fill: crash), anchor: "south")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — The cost of observation
// ═════════════════════════════════════════════════════════════

#let chart-dapper() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let data = (("1/1", 16.3), ("1/2", 9.40), ("1/4", 6.38), ("1/8", 4.12), ("1/16", 2.12), ("1/1024", -0.20))
  let x0 = 1.2
  let y0 = 0.6
  let sy = 0.18   // cm per percentage point
  let Y(v) = y0 + v * sy
  // error band ±2.5 %
  rect((x0, Y(-2.5)), (x0 + 9.6, Y(2.5)), fill: mist.lighten(20%), stroke: none)
  content((x0 + 9.55, Y(2.5) + 0.05), t("experimental error ±2.5 %", size: 4.8pt, fill: slate), anchor: "south-east")
  // axes
  line((x0, Y(-2.5)), (x0, Y(18)), stroke: 0.5pt + slate)
  line((x0, Y(0)), (x0 + 9.6, Y(0)), stroke: 0.5pt + slate)
  for v in (0, 5, 10, 15) {
    line((x0 - 0.07, Y(v)), (x0, Y(v)), stroke: 0.5pt + slate)
    content((x0 - 0.12, Y(v)), t(str(v) + " %", size: 4.8pt, fill: slate), anchor: "east")
  }
  content((x0 - 0.9, Y(18) + 0.05), t("average latency change", size: 4.8pt, fill: slate), anchor: "south-west")
  for (i, (label, v)) in data.enumerate() {
    let x = x0 + 0.5 + i * 1.55
    let c = if v > 2.5 { crash } else { heal }
    rect((x, Y(0)), (x + 0.9, Y(v)), fill: c.transparentize(20%), stroke: none)
    let lab = if v < 0 { "−0.20 %" } else { str(v) + " %" }
    content((x + 0.45, calc.max(Y(v), Y(0)) + 0.06), tb(lab, size: 5pt, fill: c), anchor: "south")
    content((x + 0.45, Y(-2.5) - 0.08), tm(label, size: 5.2pt, fill: ink), anchor: "north")
  }
  content((x0 + 4.8, Y(-2.5) - 0.45), t("fraction of requests traced", size: 4.8pt, fill: slate), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Bounded forwarding
// ═════════════════════════════════════════════════════════════

#let fig-three-responses() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x, title, c, note1, note2, kind) = {
    content((x + 1.75, 3.35), tb(title, size: 6.2pt, fill: c))
    // producer
    circle((x + 0.35, 2.2), radius: 0.3, fill: navy-soft, stroke: 0.7pt + navy)
    content((x + 0.35, 2.2), tb("P", fill: navy))
    // consumer
    circle((x + 3.2, 2.2), radius: 0.3, fill: gold-soft, stroke: 0.7pt + gold)
    content((x + 3.2, 2.2), tb("H", fill: ink))
    content((x + 3.2, 2.55), t("slow handler", size: 4.8pt, fill: gold), anchor: "south")
    // queue
    let slots = if kind == "buffer" { 4 } else { 4 }
    for k in range(slots) {
      let qx = x + 0.95 + k * 0.42
      rect((qx, 2.02), (qx + 0.34, 2.38), radius: 0.03, fill: gold-soft, stroke: 0.4pt + gold)
    }
    arr((x + 2.68, 2.2), (x + 2.88, 2.2), c: gold)
    if kind == "block" {
      arr((x + 0.68, 2.2), (x + 0.9, 2.2), c: navy)
      content((x + 0.35, 2.72), t("waits", size: 4.9pt, fill: navy), anchor: "south")
      arc((x + 0.35, 2.2), start: 20deg, stop: 160deg, radius: 0.42, anchor: "origin", stroke: (paint: navy, thickness: 0.6pt, dash: "dotted"))
    } else if kind == "buffer" {
      for k in range(5) {
        let qx = x + 0.95 + k * 0.42
        rect((qx, 1.32), (qx + 0.34, 1.68), radius: 0.03, fill: crash-soft, stroke: 0.4pt + crash)
      }
      content((x + 3.15, 1.5), tb("…", fill: crash), anchor: "west")
      arr((x + 0.68, 2.05), (x + 0.9, 1.55), c: crash)
      content((x + 1.9, 1.15), t("the queue keeps growing", size: 4.8pt, fill: crash), anchor: "north")
    } else {
      arr((x + 0.68, 2.25), (x + 0.9, 2.25), c: navy)
      envelope((x + 1.0, 2.75), w: 0.32, h: 0.21, stroke: 0.5pt + crash)
      arr((x + 0.55, 2.45), (x + 0.85, 2.7), c: crash)
      line((x + 1.18, 2.75), (x + 1.55, 2.75), stroke: (paint: crash, thickness: 0.5pt, dash: "dotted"))
      rect((x + 1.58, 2.6), (x + 2.62, 2.9), radius: 0.05, fill: heal-soft, stroke: 0.5pt + heal)
      content((x + 2.1, 2.75), t("dropped +1", size: 4.8pt, fill: heal))
    }
    content((x + 1.75, 0.75), ti(note1, fill: c), anchor: "north")
    content((x + 1.75, 0.5), ti(note2, fill: c), anchor: "north")
  }
  panel(0, "Block", navy, "backpressure: the producer", "slows to the handler's pace", "block")
  panel(3.85, "Buffer", crash, "no bound: memory grows", "until something fails", "buffer")
  panel(7.7, "Drop", heal, "load shedding: the producer", "continues, the loss is counted", "drop")
})

#let fig-routing() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // events
  content((1.55, 3.35), tb("sinal.emit of", size: 6pt, fill: navy))
  let evs = ("[http_gun, pool, checkout]", "[http_gun, request, stop]", "[shop, order, placed]")
  for (i, e) in evs.enumerate() {
    let y = 2.6 - i * 0.95
    rect((0, y - 0.25), (3.1, y + 0.25), radius: 0.06, fill: paper, stroke: 0.6pt + navy)
    content((1.55, y), tm(e, size: 4.9pt))
  }
  // route table
  rect((3.75, 0.3), (7.55, 3.05), radius: 0.1, fill: gold-soft.lighten(40%), stroke: 0.7pt + gold)
  content((5.65, 3.35), tb("Route table", size: 6pt, fill: gold.darken(10%)))
  content((5.65, 2.85), t("one value, longest prefix first", size: 4.8pt, fill: slate))
  let routes = (("[http_gun, pool]", "→ pool_observations"), ("[http_gun]", "→ http_observations"))
  for (i, (p, d)) in routes.enumerate() {
    let y = 2.3 - i * 0.72
    rect((3.95, y - 0.3), (7.35, y + 0.3), radius: 0.05, fill: paper, stroke: 0.5pt + gold)
    content((4.07, y + 0.12), tm(p, size: 4.9pt), anchor: "west")
    content((4.07, y - 0.13), t(d, size: 4.8pt, fill: slate), anchor: "west")
  }
  content((5.65, 0.82), ti("no prefix matches"))
  content((5.65, 0.57), ti("[shop, order, placed]"))
  // destinations
  let dests = (("pool_observations", "forwarder process", "sup"), ("http_observations", "forwarder process", "sup"), ("inline", "producer process", "ok"))
  for (i, (n, sb, st)) in dests.enumerate() {
    let y = 2.6 - i * 0.95
    bx((8.35, y - 0.3), (11.3, y + 0.3), none, state: st)
    content((9.825, y + 0.09), tb(n, size: 5.2pt, fill: S(st).text))
    content((9.825, y - 0.13), t(sb, size: 4.8pt, fill: S(st).text))
  }
  arr((3.15, 2.6), (3.9, 2.35), c: navy)
  arr((7.4, 2.35), (8.3, 2.6), c: gold)
  arr((3.15, 1.65), (3.9, 1.6), c: navy)
  arr((7.4, 1.6), (8.3, 1.65), c: gold)
  arr((3.15, 0.7), (4.6, 0.7), c: navy, dash: "dashed")
  arr((6.7, 0.7), (8.3, 0.7), c: navy, dash: "dashed")
})

#let fig-incarnation() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // two lifetimes of one named forwarder
  content((0, 3.95), tb("Lifetime 1", fill: navy), anchor: "west")
  rect((1.9, 3.8), (5.25, 4.1), radius: 0.05, fill: navy-soft, stroke: 0.6pt + navy)
  content((3.57, 3.95), t("its own capacity and its own count", size: 4.9pt, fill: navy))
  cross((5.42, 3.95))
  content((5.6, 4.25), t("crashes", size: 4.8pt, fill: crash), anchor: "west")
  content((0, 3.25), tb("Lifetime 2", fill: heal), anchor: "west")
  rect((6.6, 3.1), (11.2, 3.4), radius: 0.05, fill: heal-soft, stroke: 0.6pt + heal)
  content((8.9, 3.25), t("fresh capacity, counted from zero", size: 4.9pt, fill: heal))
  // drop counts
  content((0, 0.5), tb("Drop counts", fill: gold.darken(10%)), anchor: "west")
  rect((1.9, 0.25), (11.2, 0.55), radius: 0.05, fill: gold-soft, stroke: 0.6pt + gold)
  content((6.55, 0.4), t("refused, unavailable and lost: kept by name across every lifetime", size: 4.9pt, fill: ink))
  // producer P: admitted by lifetime 1, delayed
  content((0, 2.3), tb("Producer P", fill: navy), anchor: "west")
  line((1.9, 2.3), (11.2, 2.3), stroke: (paint: slate.lighten(30%), thickness: 0.5pt, dash: "dashed"))
  arr((3.0, 3.75), (3.0, 2.38), c: navy)
  content((3.08, 3.05), t("admitted by lifetime 1", size: 4.8pt, fill: navy), anchor: "west")
  rect((3.0, 2.22), (7.4, 2.38), fill: slate.lighten(55%), stroke: none)
  content((5.2, 2.15), t("delayed", size: 4.8pt, fill: slate), anchor: "north")
  bezier((7.4, 2.38), (5.15, 3.75), (7.4, 3.2), (5.7, 3.6), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"), mark: arrow-mark(crash))
  content((7.5, 2.6), t("its late send can only reach lifetime 1", size: 4.8pt, fill: crash), anchor: "west")
  // producer Q: no running forwarder
  content((0, 1.4), tb("Producer Q", fill: navy), anchor: "west")
  line((1.9, 1.4), (11.2, 1.4), stroke: (paint: slate.lighten(30%), thickness: 0.5pt, dash: "dashed"))
  circle((5.95, 1.4), radius: 0.08, fill: crash, stroke: none)
  content((5.95, 1.53), t("nothing running", size: 4.8pt, fill: crash), anchor: "south")
  arr((5.95, 1.32), (5.95, 0.6), c: crash)
  content((5.87, 0.95), t("refused, counted", size: 4.8pt, fill: crash), anchor: "east")
  arr((6.75, 0.6), (6.75, 3.05), c: heal, dash: "dashed")
  content((6.83, 1.0), t("lifetime 2 reports the counts", size: 4.8pt, fill: heal), anchor: "west")
  content((6.83, 0.77), t("when it starts", size: 4.8pt, fill: heal), anchor: "west")
})

#let fig-deployment() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // application boundary
  rect((0, 0), (8.0, 4.4), radius: 0.12, fill: navy-soft.lighten(60%), stroke: (paint: navy.lighten(30%), thickness: 0.5pt, dash: "dashed"))
  content((0.15, 4.2), tb("One BEAM node: the application", fill: navy), anchor: "west")
  // libraries
  let libs = ("HTTP client", "workflow engine", "application code")
  for (i, l) in libs.enumerate() {
    let y = 3.5 - i * 0.75
    bx((0.2, y - 0.25), (2.1, y + 0.25), t(l, size: 5pt, fill: navy))
    arr((2.15, y), (2.85, 2.75), c: navy)
  }
  content((1.15, 0.95), ti("emit typed events"))
  content((1.15, 0.72), ti("wherever work happens"))
  // registry
  bx((2.9, 2.25), (4.7, 3.25), none, state: "sup")
  content((3.8, 2.88), tb("Shared registry", size: 5.2pt))
  content((3.8, 2.6), t("+ prefix routes", size: 4.8pt))
  // inline reporter
  bx((5.4, 3.2), (7.8, 3.9), none)
  content((6.6, 3.68), tb("Metrics reporter", size: 5.2pt, fill: navy))
  content((6.6, 3.42), t("inline: counters, histograms", size: 4.8pt, fill: navy))
  arr((4.75, 3.0), (5.35, 3.5), c: navy)
  // forwarder
  bx((5.4, 1.7), (7.8, 2.6), none, state: "sup")
  content((6.6, 2.38), tb("Forwarder", size: 5.2pt))
  content((6.6, 2.12), t("routed prefix: slow handlers,", size: 4.8pt))
  content((6.6, 1.9), t("trace and log exporters", size: 4.8pt))
  arr((4.75, 2.5), (5.35, 2.15), c: gold)
  // startup bracket
  rect((2.9, 0.3), (7.8, 1.25), radius: 0.07, fill: paper, stroke: 0.5pt + gold)
  content((5.35, 1.0), tb("Started by the application's supervisor at boot", size: 5pt, fill: gold.darken(15%)))
  content((5.35, 0.72), t("reporters attach, forwarders start, routes are set;", size: 4.8pt))
  content((5.35, 0.5), t("all of it before the first request", size: 4.8pt))
  // backends
  let bes = (("Metrics backend", 3.55), ("Trace backend", 2.4), ("Log store", 1.4))
  for (n, y) in bes {
    bx((9.0, y - 0.3), (11.2, y + 0.3), t(n, size: 5pt, fill: slate), state: "ghost")
  }
  arr((7.85, 3.55), (8.95, 3.55), c: slate, dash: "dashed")
  arr((7.85, 2.3), (8.95, 2.4), c: slate, dash: "dashed")
  arr((7.85, 1.95), (8.95, 1.45), c: slate, dash: "dashed")
  content((10.1, 0.65), ti("owned by adapters"))
  content((10.1, 0.42), ti("and operations"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Handler lifetime and ownership
// ═════════════════════════════════════════════════════════════

#let fig-leak() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x, title, c, owned) = {
    content((x + 2.7, 3.6), tb(title, size: 6.2pt, fill: c))
    // the process
    circle((x + 0.7, 2.6), radius: 0.36, fill: crash-soft, stroke: 0.7pt + crash)
    content((x + 0.7, 2.6), tb("P", fill: crash))
    content((x + 0.7, 3.12), t("killed", size: 4.8pt, fill: crash), anchor: "south")
    // the registry
    rect((x + 1.85, 1.45), (x + 5.35, 3.15), radius: 0.1, fill: paper, stroke: 0.6pt + slate)
    content((x + 3.6, 2.95), tb(if owned { "Sinal's own handler table" } else { "Node-wide handler table" }))
    if owned {
      rect((x + 2.05, 2.2), (x + 5.15, 2.65), radius: 0.05, fill: mist.lighten(30%), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
      content((x + 3.6, 2.42), t("P's handler: removed", size: 4.9pt, fill: slate))
      content((x + 3.6, 1.88), ti("nothing of P's is selected", fill: heal))
      content((x + 3.6, 1.65), ti("by later occurrences", fill: heal))
      // janitor
      snode("j", (x + 1.0, 0.55), "janitor", w: 1.3, state: "sup")
      line((x + 0.7, 2.22), (x + 0.85, 0.77), stroke: (paint: heal, thickness: 0.6pt, dash: "dashed"), mark: arrow-mark(heal))
      content((x + 0.88, 1.5), tm("DOWN", size: 4.9pt, fill: heal), anchor: "west")
      arr((x + 1.68, 0.6), (x + 2.4, 1.4), c: heal)
      content((x + 2.6, 1.1), t("remove every", size: 4.8pt, fill: heal), anchor: "west")
      content((x + 2.6, 0.88), t("handler naming P", size: 4.8pt, fill: heal), anchor: "west")
    } else {
      rect((x + 2.05, 2.2), (x + 5.15, 2.65), radius: 0.05, fill: crash-soft, stroke: 0.5pt + crash)
      content((x + 3.6, 2.42), t("P's handler + captured closure", size: 4.9pt, fill: crash))
      content((x + 3.6, 1.75), ti("still selected by every occurrence", fill: crash))
      content((x + 2.7, 0.95), ti("cleanup code in P never ran: a kill", fill: crash))
      content((x + 2.7, 0.7), ti("does not run it. The entry lasts", fill: crash))
      content((x + 2.7, 0.45), ti("as long as the node.", fill: crash))
    }
  }
  panel(0, "Native: no owner", crash, false)
  line((5.65, 0.2), (5.65, 3.7), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  panel(5.95, "Sinal: every handler has an owner", heal, true)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Spans and context
// ═════════════════════════════════════════════════════════════

#let fig-span() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0, 3.55), tb("Producer process", fill: navy), anchor: "west")
  line((0.3, 2.6), (11.3, 2.6), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((11.3, 2.45), t("time", size: 4.8pt, fill: slate), anchor: "north-east")
  let ebox(x1, x2, title, lines, c, f) = {
    rect((x1, 0.9), (x2, 2.05), radius: 0.07, fill: f, stroke: 0.6pt + c)
    content(((x1 + x2) / 2, 1.86), tb(title, fill: c))
    for (k, l) in lines.enumerate() {
      content((x1 + 0.12, 1.58 - k * 0.24), tm(l, size: 4.8pt, fill: ink), anchor: "west")
    }
  }
  // t0
  line((1.0, 2.45), (1.0, 2.75), stroke: 0.8pt + navy)
  content((0.9, 2.82), t("read the monotonic clock: t₀", size: 4.9pt, fill: navy), anchor: "south-west")
  content((0.9, 3.08), t("create a fresh span context", size: 4.9pt, fill: navy), anchor: "south-west")
  ebox(0.0, 3.4, "…, start", ("system_time, monotonic_time", "start metadata", "+ telemetry_span_context"), navy, navy-soft)
  arr((1.0, 2.42), (1.0, 2.1), c: navy)
  // work
  rect((1.6, 2.48), (5.2, 2.72), radius: 0.04, fill: gold-soft, stroke: 0.5pt + gold)
  content((3.4, 2.6), t("work()", size: 5pt, fill: ink))
  // normal branch
  line((5.6, 2.45), (5.6, 2.75), stroke: 0.8pt + heal)
  content((5.6, 2.82), tm("t₁", size: 4.9pt, fill: heal), anchor: "south")
  ebox(3.75, 7.35, "…, stop", ("duration = t₁ − t₀, extra", "stop metadata", "+ the same context"), heal, heal-soft)
  arr((5.6, 2.42), (5.6, 2.1), c: heal)
  content((5.55, 0.72), t("then return the result, even an Error value", size: 4.8pt, fill: heal), anchor: "north")
  // exception branch
  cross((9.5, 2.6), size: 8pt)
  content((9.5, 2.82), tm("raise", size: 4.9pt, fill: crash), anchor: "south")
  ebox(7.7, 11.3, "…, exception", ("duration, monotonic_time", "start metadata + kind,", "reason, stacktrace, context"), crash, crash-soft)
  arr((9.5, 2.42), (9.5, 2.1), c: crash)
  content((9.5, 0.72), t("then re-raise the same exception", size: 4.8pt, fill: crash), anchor: "north")
  content((7.55, 3.12), t("one terminal or the other, never both", size: 4.8pt, fill: slate), anchor: "south")
})

#let fig-span-routing() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let proc(x, y, w, h, label, st) = {
    bx((x, y), (x + w, y + h), none, state: st)
    content((x + 0.12, y + h - 0.16), tb(label, size: 5.2pt, fill: S(st).text), anchor: "west")
  }
  let seg(x1, x2, y, label, c, f) = {
    rect((x1, y - 0.14), (x2, y + 0.14), radius: 0.03, fill: f, stroke: 0.4pt + c)
    content(((x1 + x2) / 2, y), t(label, size: 4.8pt, fill: c))
  }
  // before
  content((0, 3.75), tb("Before · native telemetry:span/3", size: 6.1pt, fill: crash), anchor: "west")
  proc(0, 2.35, 5.3, 1.1, "Producer", "ok")
  seg(0.2, 1.4, 2.75, "start handlers", crash, crash-soft)
  seg(1.5, 3.5, 2.75, "work", gold.darken(10%), gold-soft)
  seg(3.6, 5.1, 2.75, "stop handlers", crash, crash-soft)
  content((2.65, 2.1), ti("the route for [db] is ignored:", fill: crash), anchor: "north")
  content((2.65, 1.86), ti("a slow handler delays every call twice", fill: crash), anchor: "north")
  // after
  content((5.9, 3.75), tb("After · Sinal's span", size: 6.1pt, fill: heal), anchor: "west")
  proc(5.9, 2.35, 5.3, 1.1, "Producer", "ok")
  seg(6.1, 6.9, 2.75, "clocks", navy, navy-soft)
  seg(7.0, 9.4, 2.75, "work", gold.darken(10%), gold-soft)
  seg(9.5, 11.0, 2.75, "clocks", navy, navy-soft)
  proc(5.9, 0.2, 5.3, 1.05, "Forwarder for [db]", "sup")
  seg(6.1, 7.6, 0.55, "start handlers", gold.darken(15%), paper)
  seg(9.3, 10.9, 0.55, "stop handlers", gold.darken(15%), paper)
  arr((6.7, 2.58), (6.85, 0.72), c: gold)
  arr((10.1, 2.58), (10.1, 0.72), c: gold)
  content((8.45, 1.75), t("start and stop follow the route", size: 4.8pt, fill: gold.darken(15%)))
  content((8.45, 1.52), t("as any sinal.emit does", size: 4.8pt, fill: gold.darken(15%)))
  content((2.65, 0.75), ti("Unrouted spans behave the same in both:"), anchor: "north")
  content((2.65, 0.5), ti("handlers run in the producer"), anchor: "north")
})

#let fig-context() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x, title, sub, c) = {
    content((x + 1.75, 3.7), tb(title, size: 6pt, fill: c))
    content((x + 1.75, 3.43), t(sub, size: 4.8pt, fill: slate))
  }
  let unit(x, y, label, slot, st) = {
    bx((x, y - 0.45), (x + 1.5, y + 0.45), none, state: st)
    content((x + 0.75, y + 0.25), tb(label, size: 5.2pt, fill: S(st).text))
    rect((x + 0.15, y - 0.32), (x + 1.35, y + 0.02), radius: 0.04, fill: paper, stroke: 0.4pt + slate)
    content((x + 0.75, y - 0.15), tm(slot, size: 4.8pt, fill: if slot == "empty" { slate } else { navy }))
  }
  // thread-local
  panel(0, "Thread-local", "Dapper, OpenTelemetry Java", navy)
  unit(0.1, 2.5, "thread 1", "ctx", "ok")
  unit(2.0, 2.5, "thread 2", "empty", "off")
  arr((1.62, 2.5), (1.98, 2.5), c: crash)
  content((1.75, 1.75), ti("a hop needs a wrapper", fill: crash), anchor: "north")
  content((1.75, 1.5), ti("that copies the context", fill: crash), anchor: "north")
  // process dictionary
  panel(3.85, "Process dictionary", "OpenTelemetry Erlang", navy)
  unit(3.95, 2.5, "process", "ctx", "ok")
  unit(5.85, 2.5, "spawned", "empty", "off")
  arr((5.47, 2.5), (5.83, 2.5), c: crash)
  content((5.6, 1.75), ti("get_current, then attach", fill: crash), anchor: "north")
  content((5.6, 1.5), ti("in the new process", fill: crash), anchor: "north")
  // explicit
  panel(7.7, "Explicit value", "Go context, Sinal metadata", heal)
  unit(7.8, 2.5, "producer", "ctx", "ok")
  unit(9.7, 2.5, "forwarder", "ctx", "heal")
  arr((9.32, 2.5), (9.68, 2.5), c: heal)
  content((9.45, 1.75), ti("the value travels in the", fill: heal), anchor: "north")
  content((9.45, 1.5), ti("argument or the event itself", fill: heal), anchor: "north")
  line((3.67, 1.2), (3.67, 3.8), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  line((7.52, 1.2), (7.52, 3.8), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Correlation
// ═════════════════════════════════════════════════════════════

#let fig-correlation-flow() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // packages as lanes
  let pk = (("desk", "ticket.opened"), ("fabric", "run started"), ("saga", "step finished"), ("http_gun", "request stop"), ("llm_wire", "call finished"))
  for (i, (p, e)) in pk.enumerate() {
    let x = 0.2 + i * 2.2
    bx((x, 2.4), (x + 1.9, 3.1), none, state: "ok")
    content((x + 0.95, 2.88), tb(p, fill: navy))
    content((x + 0.95, 2.6), t(e, size: 4.8pt, fill: navy))
    // event chip
    rect((x, 1.4), (x + 1.9, 1.95), radius: 0.05, fill: paper, stroke: 0.5pt + slate)
    content((x + 0.95, 1.79), t("metadata", size: 4.8pt, fill: slate))
    content((x + 0.95, 1.56), tm("correlation: T41", size: 4.8pt, fill: heal))
    arr((x + 0.95, 2.37), (x + 0.95, 2.0), c: slate)
    if i < 4 { arr((x + 1.93, 2.75), (x + 2.17, 2.75), c: heal) }
  }
  content((5.6, 3.35), t("the value is passed explicitly into each call; no package reads it from the process", size: 4.9pt, fill: heal), anchor: "south")
  // collector join
  rect((2.6, 0.0), (8.6, 0.8), radius: 0.1, fill: gold-soft, stroke: 0.7pt + gold)
  content((5.6, 0.55), tb("Collector or exporter", fill: ink))
  content((5.6, 0.25), t("filters by one key; no join table between packages' own ids", size: 4.8pt, fill: slate))
  for i in range(5) {
    let x = 0.2 + i * 2.2 + 0.95
    line((x, 1.37), (calc.min(calc.max(x, 2.9), 8.3), 0.83), stroke: (paint: gold, thickness: 0.5pt), mark: arrow-mark(gold))
  }
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))

// Small title-page emblem: one emitter, three listeners, one shed
#let emblem() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  circle((0, 0.9), radius: 0.22, fill: gold, stroke: none)
  for k in range(1, 4) {
    arc((0, 0.9), start: -40deg, stop: 40deg, radius: 0.35 + k * 0.32, anchor: "origin", stroke: (paint: gold.transparentize(20% + k * 15%), thickness: 0.7pt))
  }
  for (i, y) in (1.65, 1.15, 0.65, 0.15).enumerate() {
    let shed = i == 2
    line((1.8, y), (2.4, y), stroke: (paint: if shed { crash } else { navy }, thickness: 0.6pt, dash: if shed { "dotted" } else { none }))
    circle((2.6, y), radius: 0.17, fill: if shed { crash-soft } else { navy-soft }, stroke: 0.6pt + if shed { crash } else { navy })
  }
})
