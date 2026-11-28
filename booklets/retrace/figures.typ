// ─────────────────────────────────────────────────────────────
//  Figures: every diagram and chart in the Retrace booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local drawing primitives ─────────────────────────────────

// A labelled box from its lower-left corner, in a named state colour.
#let bx(ll, w, h, body, state: "ok", size: 5.4pt, r: 0.07, name: none, dash: false) = {
  import cetz.draw: *
  let s = S(state)
  let (x, y) = ll
  let st = if dash { (paint: s.stroke, thickness: 0.6pt, dash: "densely-dashed") } else { stk(state) }
  rect((x, y), (x + w, y + h), radius: r, fill: s.fill, stroke: st, name: name)
  content((x + w / 2, y + h / 2), {
    set par(leading: 0.38em, justify: false)
    align(center, tb(body, size: size, fill: s.text))
  })
}

// A plain arrow between two points.
#let arr(a, b, c: slate, w: 0.6pt, dash: none) = {
  import cetz.draw: *
  let st = if dash == none { w + c } else { (paint: c, thickness: w, dash: dash) }
  line(a, b, stroke: st, mark: arrow-mark(c))
}

// A small numbered step marker.
#let chip(pos, body, c: navy, w: 0.9, h: 0.3, bg: none, size: 4.8pt) = {
  let paint = if bg == none { c.transparentize(85%) } else { bg }
  import cetz.draw: *
  let (x, y) = pos
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: h / 2,
    fill: paint, stroke: 0.5pt + c)
  content(pos, t(body, size: size, fill: c.darken(15%)))
}

// Diamond: a checkpoint marker.
#let diamond(pos, r: 0.13, c: gold) = {
  import cetz.draw: *
  let (x, y) = pos
  line((x, y + r), (x + r, y), (x, y - r), (x - r, y), close: true, fill: c, stroke: none)
}

// ── Cover art ────────────────────────────────────────────────

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  // deterministic faint grid of recorded ticks
  let seed = 11
  for i in range(110) {
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let x = calc.rem(seed, 1520) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let y = calc.rem(seed, 1250) / 10
    circle((x, y), radius: 0.18, fill: paper.transparentize(70% + calc.rem(i, 3) * 8%), stroke: none)
  }
  // a timeline of models and messages
  let y0 = 70
  line((10, y0), (142, y0), stroke: 0.5pt + gold.transparentize(40%))
  let xs = (18, 36, 54, 72, 90, 108, 126)
  for (i, x) in xs.enumerate() {
    if calc.rem(i, 3) == 0 {
      // checkpoint diamond
      line((x, y0 + 4.2), (x + 4.2, y0), (x, y0 - 4.2), (x - 4.2, y0), close: true,
        fill: gold, stroke: none)
    } else {
      circle((x, y0), radius: 2.6, fill: rgb("#9fb6d4"), stroke: none)
    }
    if i < xs.len() - 1 {
      // message arc above
      arc((x + 3, y0 + 3), start: 160deg, stop: 20deg, radius: 9.5, anchor: "start",
        stroke: 0.5pt + gold-soft.transparentize(30%))
    }
  }
  // the replay arrow below, running back
  line((126, y0 - 14), (18, y0 - 14), stroke: 0.7pt + heal.lighten(35%),
    mark: (end: "stealth", fill: heal.lighten(35%), scale: 0.7))
  // an inert frame
  rect((54, y0 - 46), (98, y0 - 22), radius: 1.2, fill: paper.transparentize(92%),
    stroke: (paint: paper.transparentize(50%), thickness: 0.5pt, dash: "dashed"))
  for k in range(4) {
    rect((58, y0 - 27 - k * 4.5), (58 + 30 - k * 5, y0 - 25.6 - k * 4.5), radius: 0.6,
      fill: rgb("#9fb6d4").transparentize(40% + k * 10%), stroke: none)
  }
})

#let fig-three-recordings() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let cols = (
    (0.0, "Pixels", "screen video", crash),
    (3.9, "Document", "DOM snapshot + mutations", gold),
    (7.8, "Model", "checkpoint + messages", heal),
  )
  for (x, name, sub, c) in cols {
    rect((x, 0), (x + 3.6, 4.3), radius: 0.12, fill: c.transparentize(93%), stroke: 0.6pt + c.transparentize(30%))
    content((x + 1.8, 4.02), tb(name, size: 6.4pt, fill: c.darken(10%)))
    content((x + 1.8, 3.74), ti(sub, size: 4.9pt, fill: c.darken(10%)))
  }
  // pixels: a film strip
  for k in range(5) {
    let x = 0.25 + k * 0.63
    rect((x, 2.75), (x + 0.55, 3.35), radius: 0.03, fill: paper, stroke: 0.5pt + crash.lighten(30%))
    rect((x + 0.07, 2.83), (x + 0.48, 3.0 + calc.rem(k, 3) * 0.08), fill: crash-soft, stroke: none)
  }
  // DOM: one snapshot then mutation chips
  rect((4.1, 2.68), (5.15, 3.4), radius: 0.04, fill: paper, stroke: 0.5pt + gold)
  content((4.62, 3.04), t("full DOM", size: 4.8pt, fill: gold.darken(20%)))
  for (k, l) in ("+node", "attr", "text", "input").enumerate() {
    let x = 5.6 + calc.rem(k, 2) * 0.85
    let y = 3.22 - calc.quo(k, 2) * 0.38
    chip((x, y), l, c: gold, w: 0.75, h: 0.28)
  }
  // Model: checkpoint diamond then messages
  diamond((8.15, 3.04), r: 0.17)
  content((8.15, 2.72), t("model", size: 4.8pt, fill: gold.darken(20%)))
  chip((9.05, 3.22), "Receive", c: heal, w: 0.85, h: 0.28)
  chip((10.05, 3.22), "Reserve", c: heal, w: 0.85, h: 0.28)
  chip((9.55, 2.84), "Release", c: heal, w: 0.85, h: 0.28)
  // rows of properties
  let rows = (
    ("Replay needs", ("a video player", "a DOM rebuilt in a script-free frame", "the build's reducer and view")),
    ("Sees by default", ("everything painted", "every text node not masked", "only what the app projects")),
    ("Can answer", ("what was on screen", "what the page showed", "what the program believed")),
  )
  for (i, (label, vals)) in rows.enumerate() {
    let y = 2.2 - i * 0.72
    for (j, (x, _, _, c)) in cols.enumerate() {
      content((x + 0.18, y + 0.12), t(upper(label), size: 4.8pt, fill: slate, tracking: 0.06em), anchor: "west")
      content((x + 0.18, y - 0.14), t(vals.at(j), size: 5.2pt, fill: ink), anchor: "west")
    }
  }
})

#let fig-session-path() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let band(x0, x1, label, c) = {
    rect((x0, -0.2), (x1, 3.95), radius: 0.12, fill: c.transparentize(94%), stroke: (paint: c.transparentize(40%), thickness: 0.5pt, dash: "dotted"))
    content(((x0 + x1) / 2, 3.75), t(label, size: 4.9pt, fill: c.darken(10%), tracking: 0.05em))
  }
  band(0.0, 3.75, "the user's device", navy)
  band(3.95, 7.55, "the host", gold)
  band(7.75, 11.4, "inspection, later", heal)
  bx((0.2, 2.55), 1.5, 0.75, "Live app
update · view", state: "ok")
  bx((2.05, 2.55), 1.5, 0.75, "Recorder
+ outbox", state: "ok")
  bx((4.15, 2.55), 1.5, 0.75, "Ingest
ordered · idempotent", state: "sup", size: 5pt)
  bx((5.85, 2.55), 1.5, 0.75, "Database
hot copy", state: "sup")
  bx((7.95, 2.55), 1.5, 0.75, "Object store
cold archive", state: "sup")
  arr((1.72, 2.92), (2.03, 2.92))
  arr((3.57, 2.92), (4.13, 2.92), c: navy)
  arr((5.67, 2.92), (5.83, 2.92), c: gold)
  arr((7.37, 2.92), (7.93, 2.92), c: gold)
  content((1.85, 2.42), ti("safe model + msg", size: 4.8pt), anchor: "north")
  content((3.85, 2.42), t("batch · ack", size: 4.8pt, fill: navy), anchor: "north")
  content((7.65, 2.42), ti("after idle", size: 4.8pt), anchor: "north")
  bx((9.75, 1.0), 1.5, 0.75, "Replay frame
inert view", state: "heal")
  bx((7.95, 1.0), 1.5, 0.75, "Viewer
clock · seek", state: "heal")
  bx((5.85, 1.0), 1.5, 0.75, "Read range
verified", state: "sup")
  bx((9.75, 2.55), 1.5, 0.75, "Build that
recorded it", state: "ghost", dash: true)
  arr((6.6, 2.53), (6.6, 1.77), c: gold)
  arr((8.7, 2.53), (6.95, 1.77), c: gold)
  arr((7.37, 1.37), (7.93, 1.37), c: heal)
  arr((9.47, 1.37), (9.73, 1.37), c: heal)
  arr((10.5, 2.53), (10.5, 1.77), c: heal)
  content((8.7, 0.88), ti("selects by build", size: 4.8pt), anchor: "north")
  content((10.5, 0.88), ti("no effects run", size: 4.8pt, fill: heal), anchor: "north")
  content((0.2, 1.45), t("The application decides:", size: 5pt, fill: slate), anchor: "west")
  content((0.2, 1.15), t("what is safe · a pure reducer · the view", size: 5pt, fill: ink), anchor: "west")
  content((0.2, 0.75), t("The host decides:", size: 5pt, fill: slate), anchor: "west")
  content((0.2, 0.45), t("auth · tenancy · consent · retention", size: 5pt, fill: ink), anchor: "west")
})

#let fig-mvu() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // pure region
  rect((0, 0.55), (6.1, 4.15), radius: 0.18, fill: heal-soft.transparentize(55%), stroke: (paint: heal, thickness: 0.6pt, dash: "dashed"))
  content((0.2, 3.95), t("pure: same inputs, same outputs", size: 5pt, fill: heal, style: "italic"), anchor: "west")
  bx((0.4, 2.45), 2.3, 1.0, "update(model, msg)\n→ #(model, Effect)", state: "ok", size: 5.2pt)
  bx((3.5, 2.45), 2.3, 1.0, "view(model)\n→ Element(msg)", state: "ok", size: 5.2pt)
  diamond((3.1, 1.25), r: 0.2)
  content((3.1, 0.82), t("model", size: 4.9pt, fill: gold.darken(20%)))
  arr((1.55, 2.43), (2.88, 1.36), c: navy)
  arr((3.32, 1.36), (4.65, 2.43), c: navy)
  // runtime
  bx((7.0, 2.45), 2.0, 1.0, "Lustre runtime", state: "sup", size: 5.6pt)
  bx((7.0, 0.55), 2.0, 1.0, "The world\nDOM · HTTP · timers", state: "ghost", size: 5.2pt)
  // view → DOM events
  arr((5.82, 3.15), (6.98, 3.15), c: navy)
  content((6.4, 3.25), t("render", size: 4.8pt, fill: navy), anchor: "south")
  // update → effects out
  bezier((2.7, 3.47), (7.4, 3.47), (3.3, 4.6), (6.8, 4.6), stroke: 0.6pt + gold, mark: arrow-mark(gold))
  content((5.05, 4.45), t("Effect: a description, not an action", size: 4.9pt, fill: gold.darken(15%)), anchor: "south")
  arr((8.0, 2.43), (8.0, 1.57), c: gold)
  content((8.1, 2.0), t("performs", size: 4.8pt, fill: gold.darken(15%)), anchor: "west")
  // results come back as messages
  bezier((7.0, 0.85), (0.7, 2.43), (4.2, -0.3), (0.5, 0.9), stroke: 0.7pt + crash, mark: arrow-mark(crash))
  content((4.3, 0.18), t("clicks, replies, clock ticks return as msg", size: 4.9pt, fill: crash), anchor: "north")
  content((9.3, 3.05), t("every input", size: 4.8pt, fill: crash), anchor: "west")
  content((9.3, 2.82), t("enters as a", size: 4.8pt, fill: crash), anchor: "west")
  content((9.3, 2.59), t("message", size: 4.8pt, fill: crash), anchor: "west")
})

#let fig-fold() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let xs = (0.5, 2.2, 3.9, 5.6, 7.3, 9.0, 10.7)
  let msgs = ("Receive", "Reserve", "Reserve", "Release", "Receive", "Reserve")
  for (i, x) in xs.enumerate() {
    if i == 0 or i == 4 {
      diamond((x, 2.0), r: 0.24)
    } else {
      circle((x, 2.0), radius: 0.24, fill: navy-soft, stroke: 0.6pt + navy)
    }
    content((x, 2.0), tb("m" + str(i), size: 4.8pt, fill: if i == 0 or i == 4 { paper } else { navy }))
    if i < xs.len() - 1 {
      arr((x + 0.28, 2.0), (xs.at(i + 1) - 0.28, 2.0), c: slate)
      content(((x + xs.at(i + 1)) / 2, 2.12), t(msgs.at(i), size: 4.8pt, fill: heal.darken(10%)), anchor: "south")
      content(((x + xs.at(i + 1)) / 2, 1.88), tm("seq " + str(i + 1), size: 4.8pt, fill: slate), anchor: "north")
    }
  }
  content((0.0, 3.0), tb("Live: each accepted message produces the next model", size: 5.4pt, fill: navy), anchor: "west")
  // replay from the start
  line((0.5, 1.05), (9.0, 1.05), stroke: 1.6pt + navy.transparentize(55%), mark: arrow-mark(navy))
  content((0.0, 1.28), t("from m0: decode, then reduce seq 1 … 5", size: 5pt, fill: navy), anchor: "west")
  // replay from checkpoint
  line((7.3, 0.35), (9.0, 0.35), stroke: 1.6pt + heal.transparentize(35%), mark: arrow-mark(heal))
  content((7.2, 0.35), t("from checkpoint m4: decode m4, reduce seq 5", size: 5pt, fill: heal), anchor: "east")
  content((9.15, 0.72), t("same m5", size: 5pt, fill: ink), anchor: "west")
  line((9.1, 0.4), (9.1, 1.0), stroke: 0.4pt + slate)
})

#let fig-nondeterminism() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x0, title, live) = {
    content((x0 + 2.75, 4.15), tb(title, size: 6.2pt, fill: if live { navy } else { heal }))
    bx((x0 + 1.7, 1.75), 2.1, 0.9, "pure reducer\n(model, msg)", state: if live { "ok" } else { "heal" }, size: 5.2pt)
    let ins = ("click Reserve", "HTTP reply 200", "clock: 1 503 ms", "random: 0.42", "native reply")
    for (i, l) in ins.enumerate() {
      let y = 3.55 - i * 0.48
      if live {
        chip((x0 + 0.68, y), l, c: navy, w: 1.36, h: 0.3)
        arr((x0 + 1.38, y), (x0 + 1.68, 2.2 + (2 - i) * 0.12), c: navy.lighten(30%), w: 0.45pt)
      } else {
        chip((x0 + 0.68, y), l, c: heal, w: 1.36, h: 0.3, bg: heal-soft)
        arr((x0 + 1.38, y), (x0 + 1.68, 2.2 + (2 - i) * 0.12), c: heal.lighten(20%), w: 0.45pt)
      }
    }
    if live {
      bx((x0 + 4.25, 2.95), 1.3, 0.6, "effects\ninterpreter", state: "sup", size: 4.9pt)
      arr((x0 + 3.82, 2.5), (x0 + 4.23, 3.05), c: gold)
      content((x0 + 4.9, 2.8), ti("HTTP, store,", size: 4.8pt), anchor: "north")
      content((x0 + 4.9, 2.56), ti("native calls", size: 4.8pt), anchor: "north")
      bx((x0 + 0.0, 0.25), 5.5, 0.55, "recorded: every message the reducer saw, results included", state: "ok", size: 4.9pt)
      arr((x0 + 2.75, 1.73), (x0 + 2.75, 0.82), c: navy)
    } else {
      bx((x0 + 4.25, 2.95), 1.3, 0.6, "no\ninterpreter", state: "off", size: 4.9pt)
      content((x0 + 4.9, 2.8), ti("nothing leaves", size: 4.8pt, fill: crash), anchor: "north")
      content((x0 + 4.9, 2.56), ti("the frame", size: 4.8pt, fill: crash), anchor: "north")
      bx((x0 + 0.0, 0.25), 5.5, 0.55, "read back from the recording, in sequence order", state: "heal", size: 4.9pt)
      arr((x0 + 2.75, 0.82), (x0 + 2.75, 1.73), c: heal)
    }
  }
  panel(0, "Live: inputs arrive from the world", true)
  line((5.8, 0.2), (5.8, 4.3), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  panel(6.0, "Replay: the same inputs, from the log", false)
})

#let fig-batches() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let X(ms) = 0.4 + ms / 1000 * 1.6
  // axis
  line((0.2, 1.0), (11.3, 1.0), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  for s in range(0, 6) {
    line((X(s * 1000), 1.0), (X(s * 1000), 0.93), stroke: 0.5pt + slate)
    content((X(s * 1000), 0.86), t(str(s) + " s", size: 4.8pt, fill: slate), anchor: "north")
  }
  content((11.3, 0.86), t("elapsed", size: 4.8pt, fill: slate), anchor: "north-east")
  // observations (ms)
  let obs = (300, 700, 1100, 2600, 2800, 3300, 3700, 5600)
  // batches by 1 s window from first observation
  let batches = ((300, 1300, (0, 1, 2)), (2600, 3600, (3, 4, 5)), (3700, 4700, (6,)), (5600, 6600, (7,)))
  for (b, (start, end, members)) in batches.enumerate() {
    rect((X(start), 1.12), (X(end), 1.62), radius: 0.06, fill: gold-soft.transparentize(35%), stroke: (paint: gold, thickness: 0.4pt, dash: "dotted"))
    diamond((X(start) - 0.0, 2.05), r: 0.14)
    line((X(start), 1.9), (X(start), 1.62), stroke: 0.4pt + gold)
    content((X(start) + 0.17, 2.05), t("checkpoint " + str(b + 1), size: 4.8pt, fill: gold.darken(20%)), anchor: "west")
  }
  for (i, o) in obs.enumerate() {
    circle((X(o), 1.37), radius: 0.09, fill: navy, stroke: none)
    content((X(o), 1.37), tb(str(i + 1), size: 4.8pt, fill: paper))
  }
  // window annotation
  line((X(300), 2.55), (X(1300), 2.55), stroke: 0.5pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.4))
  content((X(800), 2.62), t("flush window, 1 s", size: 4.8pt, fill: gold.darken(15%)), anchor: "south")
  // seek points
  for (start, _, _) in batches {
    line((X(start), 0.6), (X(start), 0.25), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  }
  content((X(3800), 0.3), t("ranges start only at checkpoints", size: 4.8pt, fill: heal), anchor: "west")
  content((0.2, 3.15), t("The batch closes when its window ends, at 128 entries, near half the byte limit, on flush or on stop.", size: 4.9pt, fill: slate), anchor: "west")
})

#let fig-redaction-where() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // Top: document recording
  content((0, 4.25), tb("Document recording: private text reaches the recorder", size: 5.8pt, fill: crash), anchor: "west")
  let stages-top = ("Page DOM\nall text", "Recorder\nmask rules", "Network", "Vendor\nstorage", "Player")
  for (i, s) in stages-top.enumerate() {
    let x = 0.1 + i * 2.3
    bx((x, 3.0), 1.8, 0.8, s, state: if i == 0 { "crash" } else { "ghost" }, size: 5pt)
    if i < 4 { arr((x + 1.82, 3.4), (x + 2.28, 3.4), c: crash) }
  }
  // leak line through
  line((1.0, 2.88), (10.2, 2.88), stroke: (paint: crash, thickness: 0.8pt, dash: "dashed"))
  content((5.6, 2.78), t("a selector that misses one field carries it all the way to the player", size: 4.9pt, fill: crash), anchor: "north")
  // Bottom: model projection
  content((0, 1.95), tb("Model recording: the application projects before encoding", size: 5.8pt, fill: heal), anchor: "west")
  let stages-bot = ("Live model\nprivate fields", "Safe projection\n(application)", "Encoders\nsafe JSON", "Queue · server", "Viewer\n+ frame")
  for (i, s) in stages-bot.enumerate() {
    let x = 0.1 + i * 2.3
    let st = if i == 0 { "crash" } else if i == 1 { "sup" } else { "heal" }
    bx((x, 0.7), 1.8, 0.8, s, state: st, size: 5pt)
    if i < 4 { arr((x + 1.82, 1.1), (x + 2.28, 1.1), c: if i == 0 { crash } else { heal }) }
  }
  line((1.0, 0.58), (3.3, 0.58), stroke: (paint: crash, thickness: 0.8pt, dash: "dashed"))
  line((3.3, 0.45), (3.3, 0.71), stroke: 1.2pt + heal)
  content((3.45, 0.42), t("private values stop here; nothing downstream can recover them", size: 4.9pt, fill: heal), anchor: "north-west")
})

#let fig-placeholder() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let row(y, title, input, input-state, rule, outcome, ostate, note, tc) = {
    content((0, y + 0.78), tb(title, size: 5.6pt, fill: tc), anchor: "west")
    bx((0.0, y), 2.45, 0.6, input, state: input-state, size: 5pt)
    arr((2.48, y + 0.3), (3.0, y + 0.3))
    bx((3.02, y), 2.9, 0.6, rule, state: "ok", size: 5pt)
    arr((5.95, y + 0.3), (6.47, y + 0.3))
    bx((6.5, y), 1.7, 0.6, outcome, state: ostate, size: 5.2pt)
    content((8.4, y + 0.3), t(note, size: 4.9pt, fill: tc), anchor: "west")
  }
  row(3.2, "Live", "label = \"x\"", "crash", "validate: at least 3 characters", "Invalid", "ok", "what the user saw", navy)
  row(1.75, "Replay by replacement", "label = \"Protected content\"", "ghost", "validate: at least 3 characters", "Valid", "crash", "a decision that never happened", crash)
  row(0.3, "Replay by observation", "present · validation: invalid", "heal", "adopt: check consistency only", "Invalid", "heal", "the recorded decision", heal)
})

#let fig-frame() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  rect((0, 0), (11.3, 4.3), radius: 0.15, fill: navy-soft.transparentize(60%), stroke: 0.7pt + navy)
  content((0.2, 4.08), tb("Viewer page · trusted", size: 5.6pt, fill: navy), anchor: "west")
  bx((0.25, 2.55), 2.3, 1.15, "Viewer
sessions · clock
build resolver", state: "ok", size: 5pt)
  bx((0.25, 0.35), 2.3, 1.25, "Recording store
verified ranges", state: "sup", size: 5pt)
  arr((1.4, 1.62), (1.4, 2.53), c: gold)
  rect((2.95, 0.25), (11.05, 3.85), radius: 0.12, fill: paper, stroke: (paint: heal, thickness: 0.8pt, dash: "dashed"))
  content((3.1, 3.65), tb("Sandboxed frame · the recording's own build", size: 5.4pt, fill: heal), anchor: "west")
  let attrs = ("scripts, but no shared origin", "no network access", "no referrer", "messages checked: window,", "  origin, version, nonce")
  for (i, a) in attrs.enumerate() {
    content((3.1, 1.95 - i * 0.27), t(a, size: 4.9pt, fill: heal.darken(10%)), anchor: "west")
  }
  rect((6.75, 0.45), (10.85, 3.45), radius: 0.1, fill: heal-soft.transparentize(50%), stroke: 0.6pt + heal)
  content((8.8, 3.25), tb("Historical application", size: 5.2pt, fill: heal))
  bx((6.95, 2.05), 3.7, 0.75, "reducer over recorded messages
→ validated snapshots", state: "heal", size: 4.9pt)
  bx((6.95, 0.65), 3.7, 1.05, "inert view of one snapshot

its messages are discarded", state: "ok", size: 4.9pt)
  arr((8.8, 2.03), (8.8, 1.72), c: heal)
  arr((2.57, 3.15), (6.73, 3.15), c: gold, w: 0.7pt)
  content((4.65, 3.22), t("load range · seek to t", size: 4.8pt, fill: gold.darken(15%)), anchor: "south")
  arr((6.73, 2.45), (2.57, 2.75), c: navy, w: 0.6pt, dash: "dashed")
  content((4.65, 2.52), t("loaded · or refused", size: 4.8pt, fill: navy), anchor: "north")
})

#let fig-identities() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((0.0, 1.6), 1.9, 0.9, "Source revision\ngit SHA", state: "ghost", size: 5.2pt)
  content((0.95, 1.45), ti("provenance only", size: 4.8pt), anchor: "north")
  for (i, (y, cfg, id)) in ((2.9, "config A · toolchain 1", "build b-0417"), (0.3, "config B · toolchain 2", "build b-0418")).enumerate() {
    bezier((1.92, 2.05), (3.0, y + 0.45), (2.4, 2.05), (2.5, y + 0.45), stroke: 0.6pt + slate, mark: arrow-mark(slate))
    content((3.97, y + 0.95), ti(cfg, size: 4.8pt), anchor: "south")
    bx((3.02, y), 1.9, 0.9, "Build identity\n" + id, state: "sup", size: 5.2pt)
    bx((5.6, y + 0.48), 1.95, 0.5, "live bundle", state: "ok", size: 5pt)
    bx((5.6, y - 0.08), 1.95, 0.5, "replay artifact", state: "heal", size: 5pt)
    arr((4.94, y + 0.6), (5.58, y + 0.73), c: gold)
    arr((4.94, y + 0.3), (5.58, y + 0.17), c: gold)
    bx((8.2, y - 0.05), 1.65, 0.6, "digest (after\nbundling)", state: "ghost", size: 4.9pt)
    arr((7.57, y + 0.17), (8.18, y + 0.25), c: slate)
    arr((9.87, y + 0.25), (10.4, y + 0.25), c: slate)
  }
  rect((10.42, -0.1), (11.3, 3.9), radius: 0.08, fill: mist, stroke: 0.5pt + slate)
  content((10.86, 1.9), text(font: sans-semi, size: 5pt, fill: slate)[#std.rotate(-90deg, reflow: true)[release manifest, outside the bundle]])
  content((6.57, 4.25), t("one identity per live/replay pairing, allocated before bundling", size: 4.9pt, fill: gold.darken(20%)), anchor: "south")
})

#let fig-skew() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let X(d) = 0.6 + d * 1.0
  line((0.3, 3.4), (11.2, 3.4), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  content((11.2, 3.55), t("time", size: 4.8pt, fill: slate), anchor: "south-east")
  for (d, l, c) in ((0.5, "deploy b-0417", navy), (5.5, "deploy b-0418", heal)) {
    line((X(d), 3.25), (X(d), 3.55), stroke: 1pt + c)
    content((X(d), 3.62), tb(l, size: 4.9pt, fill: c), anchor: "south")
  }
  let lane(y, label, from, to, build, c) = {
    content((0.0, y), t(label, size: 4.9pt, fill: ink), anchor: "west")
    rect((X(from), y - 0.14), (X(to), y + 0.14), radius: 0.14, fill: c.transparentize(70%), stroke: none)
    content(((X(from) + X(to)) / 2, y), tm(build, size: 4.8pt, fill: c.darken(25%)))
  }
  lane(2.8, "fresh tab", 1.6, 4.6, "session · b-0417", navy)
  lane(2.3, "cached tab", 3.0, 8.4, "session · b-0417", navy)
  lane(1.8, "new tab", 6.2, 9.6, "session · b-0418", heal)
  content((X(3.0), 2.05), ti("still running b-0417 after the deploy", size: 4.8pt, fill: navy), anchor: "west")
  line((0.3, 1.3), (11.2, 1.3), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  content((0.0, 1.0), tb("Viewer, later:", size: 5.2pt, fill: navy), anchor: "west")
  bx((2.2, 0.0), 2.6, 0.75, "b-0417 session\n→ artifact b-0417", state: "heal", size: 5pt)
  bx((5.2, 0.0), 2.6, 0.75, "b-0418 session\n→ artifact b-0418", state: "heal", size: 5pt)
  bx((8.2, 0.0), 2.9, 0.75, "b-0391 session, artifact gone\n→ refuse and explain", state: "crash", size: 5pt)
})


#let chart-backoff() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 1.0
  let y0 = 0.4
  let H = 3.0
  let Y(s) = y0 + s / 60 * H
  // grid
  for (s, l) in ((0, "0"), (15, "15 s"), (30, "30 s"), (45, "45 s"), (60, "60 s")) {
    line((x0, Y(s)), (x0 + 9.8, Y(s)), stroke: (paint: mist.darken(5%), thickness: 0.4pt, dash: "dotted"))
    content((x0 - 0.1, Y(s)), t(l, size: 4.8pt, fill: slate), anchor: "east")
  }
  line((x0, y0), (x0 + 9.8, y0), stroke: 0.5pt + slate)
  for n in range(1, 10) {
    let step = calc.min(60, 1.5 * calc.pow(2, n - 1))
    let x = x0 + (n - 0.5) * 1.08
    rect((x - 0.28, Y(step / 2)), (x + 0.28, Y(step)), radius: 0.05, fill: crash.transparentize(45%), stroke: none)
    rect((x - 0.28, Y(0)), (x + 0.28, Y(step / 2)), radius: 0.0, fill: crash.transparentize(88%), stroke: none)
    content((x, Y(step) + 0.06), t(if step < 10 { str(step) } else { str(int(step)) }, size: 4.8pt, fill: crash.darken(10%)), anchor: "south")
    content((x, y0 - 0.08), t(str(n), size: 4.8pt, fill: slate), anchor: "north")
  }
  content((x0 + 4.9, y0 - 0.38), t("consecutive failed passes", size: 4.8pt, fill: slate), anchor: "north")
  content((x0 + 0.1, Y(57)), t("wait is uniform in [step/2, step]; step = min(60 s, 1.5 s × 2ⁿ⁻¹)", size: 5pt, fill: ink), anchor: "west")
  content((x0 + 0.1, Y(51)), ti("a delivered batch resets the count", size: 4.9pt), anchor: "west")
})

#let fig-late-put() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let X(t) = 1.5 + t * 0.98
  let lane(y, name) = {
    content((0.0, y), t(name, size: 5pt, fill: ink), anchor: "west")
    line((X(0), y), (X(10), y), stroke: (paint: mist.darken(15%), thickness: 0.4pt, dash: "dotted"))
  }
  let seg(a, b, y, label, fill, stroke, tc, dash: false) = {
    rect((X(a), y - 0.12), (X(b), y + 0.12), radius: 0.05, fill: fill,
      stroke: if dash { (paint: stroke, thickness: 0.4pt, dash: "dashed") } else { 0.4pt + stroke })
    content(((X(a) + X(b)) / 2, y), t(label, size: 4.8pt, fill: tc))
  }
  // naive
  content((0.0, 4.35), tb("Inferring quiescence from a timeout", size: 5.8pt, fill: crash), anchor: "west")
  lane(3.8, "Worker")
  lane(3.3, "Erasure")
  lane(2.8, "Object store")
  seg(0.2, 1.0, 3.8, "admit", navy-soft, navy, navy)
  seg(1.0, 6.2, 3.8, "paused: GC, suspended VM, slow network", mist, slate, slate, dash: true)
  seg(2.2, 5.8, 3.3, "timeout ⇒ “done”, delete keys", crash-soft, crash, crash)
  content((X(7.0), 3.3), tb("reports Erased", size: 4.9pt, fill: crash), anchor: "west")
  arr((X(6.3), 3.68), (X(6.6), 2.93), c: crash)
  seg(6.6, 9.6, 2.8, "late PUT publishes the object", crash, crash, paper)
  // retrace
  content((0.0, 1.95), tb("Retrace: the attempt is a durable fact", size: 5.8pt, fill: heal), anchor: "west")
  lane(1.4, "Worker")
  lane(0.9, "Erasure")
  lane(0.4, "Object store")
  seg(0.2, 1.0, 1.4, "admit", navy-soft, navy, navy)
  seg(1.0, 6.2, 1.4, "same pause", mist, slate, slate, dash: true)
  seg(2.2, 6.5, 0.9, "one writer unresolved, key kept", gold-soft, gold, gold.darken(20%))
  arr((X(6.3), 1.28), (X(6.6), 0.53), c: navy)
  seg(6.6, 7.9, 0.4, "PUT lands", navy-soft, navy, navy)
  seg(7.9, 10.0, 0.9, "delete → Erased", heal-soft, heal, heal)
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
