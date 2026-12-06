// ─────────────────────────────────────────────────────────────
//  Figures: every diagram and chart in the Fabric booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// A rounded box centred at pos, with one or two lines of text
#let rbox(pos, w, h, state, title, sub: none, size: 5.4pt, name: none) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: 0.07,
    fill: s.fill, stroke: stk(state), name: name)
  if sub == none {
    content(pos, tb(title, size: size, fill: s.text))
  } else {
    content((x, y + 0.09), tb(title, size: size, fill: s.text))
    content((x, y - 0.12), t(sub, size: 4.8pt, fill: s.text))
  }
}

// A step marker: a gold disc with a number
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

// A crash mark
#let cross(pos, size: 8pt) = cetz.draw.content(pos, tb("×", size: size, fill: crash))

// Fletcher state pill
#let pill(name, sub, c, w: 54pt) = box(width: w, inset: (y: 5pt), radius: 11pt,
  fill: c.transparentize(85%), stroke: 0.7pt + c,
  align(center, { set par(leading: 0.38em, justify: false); tb(name, size: 5.8pt, fill: c.darken(15%)); if sub != none { linebreak(); ti(sub, size: 4.7pt) } }))
#let elab(body, c: slate) = t(body, size: 4.8pt, fill: c)

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  // woven threads: warp and weft
  for i in range(19) {
    let x = 6 + i * 8
    line((x, 0), (x, 120), stroke: 0.35pt + rgb("#2c3d57"))
  }
  for j in range(15) {
    let y = 4 + j * 8
    line((0, y), (152, y), stroke: 0.35pt + rgb("#2c3d57"))
  }
  // the loop: a gold ring of turns
  let cx = 76
  let cy = 64
  let n = 10
  for k in range(n) {
    let a = k * 360deg / n + 90deg
    let p = (cx + 34 * calc.cos(a), cy + 34 * calc.sin(a))
    let q = (cx + 34 * calc.cos(a - 360deg / n), cy + 34 * calc.sin(a - 360deg / n))
    line(p, q, stroke: 0.6pt + gold.transparentize(35%))
  }
  for k in range(n) {
    let a = k * 360deg / n + 90deg
    let p = (cx + 34 * calc.cos(a), cy + 34 * calc.sin(a))
    let c = if k == 3 { crash.lighten(10%) } else if k == 7 { heal.lighten(20%) } else { gold }
    for r in (4.6, 3.6) { circle(p, radius: r, fill: c.transparentize(88%), stroke: none) }
    circle(p, radius: 2.3, fill: c, stroke: none)
  }
  // the fence: a straight gold bar across the centre, the authority line
  rect((cx - 14, cy - 1.2), (cx + 14, cy + 1.2), radius: 1, fill: gold.transparentize(20%), stroke: none)
  circle((cx, cy), radius: 9, stroke: (paint: gold.transparentize(50%), thickness: 0.4pt, dash: "dotted"))
})

#let mini-loop() = cetz.canvas(length: 0.8cm, {
  import cetz.draw: *
  rbox((0, 0), 1.3, 0.42, "ok", "Model")
  rbox((3.4, 0), 1.3, 0.42, "sup", "Policy")
  rbox((6.8, 0), 1.3, 0.42, "heal", "Tool")
  line((0.67, 0.05), (2.73, 0.05), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  line((4.07, 0.05), (6.13, 0.05), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  bezier((6.8, -0.23), (0, -0.23), (6.0, -1.0), (0.8, -1.0), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((3.4, -0.95), ti("observation", size: 5pt))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — The agent loop
// ═════════════════════════════════════════════════════════════

#let fig-loop() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // transcript column
  rect((0, 0), (2.3, 4.2), radius: 0.1, fill: paper, stroke: 0.6pt + mist.darken(20%))
  content((1.15, 4.42), tb("Transcript", size: 6pt, fill: navy))
  let rows = (("system", slate), ("user", navy), ("assistant · calls", gold), ("tool results", heal), ("assistant · calls", gold), ("tool results", heal), ("assistant · answer", navy))
  for (i, (r, c)) in rows.enumerate() {
    let y = 3.85 - i * 0.55
    rect((0.15, y - 0.19), (2.15, y + 0.19), radius: 0.05, fill: c.transparentize(85%), stroke: 0.4pt + c)
    content((1.15, y), t(r, size: 4.9pt, fill: c.darken(15%)))
  }
  // model
  rbox((4.6, 3.3), 1.7, 0.55, "ok", "Model call", sub: "reads the transcript")
  line((2.35, 3.3), (3.72, 3.3), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  // reply split
  rbox((4.6, 2.0), 1.7, 0.55, "sup", "Reply", sub: "answer or tool calls")
  line((4.6, 3.0), (4.6, 2.3), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  // final
  rbox((7.6, 2.0), 1.7, 0.55, "dark", "Final answer", sub: "the loop ends")
  line((5.47, 2.0), (6.73, 2.0), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  content((6.1, 2.12), t("answer", size: 4.8pt, fill: navy), anchor: "south")
  // tools
  rbox((4.6, 0.6), 1.7, 0.55, "heal", "Tools run", sub: "one per call")
  line((4.6, 1.7), (4.6, 0.9), stroke: 0.6pt + gold, mark: arrow-mark(gold))
  content((4.7, 1.3), t("calls", size: 4.8pt, fill: gold), anchor: "west")
  // observation back
  line((3.73, 0.6), (2.35, 0.6), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((3.05, 0.48), t("observations", size: 4.8pt, fill: heal), anchor: "north")
  // fabric additions
  rect((8.95, -0.05), (11.35, 4.25), radius: 0.12, fill: gold-soft.lighten(40%), stroke: (paint: gold, thickness: 0.5pt, dash: "dashed"))
  content((10.15, 4.0), tb("What Fabric adds", size: 5.6pt, fill: gold.darken(10%)))
  let adds = ("a turn budget", "a decoded answer", "a policy per call", "a fence per body", "a committed record", "a typed outcome")
  for (i, a) in adds.enumerate() {
    content((9.15, 3.55 - i * 0.6), t("◆ " + a, size: 5pt, fill: ink), anchor: "west")
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — Tools
// ═════════════════════════════════════════════════════════════

#let fig-classify() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  rbox((1.0, 2.0), 1.7, 0.5, "heal", "Handler body")
  // outcomes
  let ys = (3.3, 2.45, 1.55, 0.7)
  let labs = ("Ok(output)", "Error(e) → Explain", "Error(e) → Uncertain", "crash · timeout · lost task")
  let cols = (heal, gold, crash, crash)
  for (i, y) in ys.enumerate() {
    line((1.87, 2.0), (3.3, y), stroke: 0.55pt + cols.at(i), mark: arrow-mark(cols.at(i)))
    content((3.4, y), t(labs.at(i), size: 5pt, fill: cols.at(i).darken(10%)), anchor: "west")
  }
  let res = (("Succeeded", "the model reads the result", "heal"), ("ToolFailed", "the model reads {\"error\": …}", "sup"), ("Uncertain", "the run stops before its next turn", "crash"), ("Uncertain", "unless the tool declared replay", "crash"))
  for (i, (n, s, st)) in res.enumerate() {
    let y = ys.at(i)
    line((6.4, y), (7.0, y), stroke: 0.5pt + slate, mark: arrow-mark(slate))
    rbox((8.45, y), 2.8, 0.5, st, n, sub: s, size: 5.2pt)
  }
  content((5.0, -0.1), ti("classify is required: Fabric has no default for a typed error"), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Bounds
// ═════════════════════════════════════════════════════════════

#let fig-turn-limit() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lane(y, title, c, cells) = {
    content((0, y + 0.42), tb(title, size: 5.8pt, fill: c), anchor: "west")
    for (i, (lab, st)) in cells.enumerate() {
      let x = 0.75 + i * 1.75
      rbox((x, y), 1.5, 0.42, st, lab, size: 5pt)
      if i < cells.len() - 1 { line((x + 0.77, y), (x + 0.98, y), stroke: 0.5pt + slate, mark: arrow-mark(slate)) }
    }
  }
  lane(1.6, "Upstream oracle · limit of 2 model calls", crash, (("model call 1", "ok"), ("tool runs", "heal"), ("model call 2", "ok"), ("tool runs", "crash"), ("no call left", "off"), ("result unread", "ghost")))
  lane(0.2, "Fabric · max_turns 2", heal, (("model call 1", "ok"), ("tool runs", "heal"), ("model call 2", "ok"), ("tool refused", "sup"), ("TurnLimit", "dark")))
  content((0.75 + 3 * 1.75, 1.05), ti("an effect no turn can read", fill: crash), anchor: "north")
  content((0.75 + 3 * 1.75, -0.35), ti("admission refuses it", fill: gold.darken(15%)), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Policy and approval
// ═════════════════════════════════════════════════════════════

#let fig-gate() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  rbox((0.8, 2.2), 1.45, 0.55, "ok", "Model", sub: "proposes a call")
  rbox((2.85, 2.2), 1.5, 0.55, "ghost", "Decode", sub: "input codec")
  rbox((5.0, 2.2), 1.6, 0.6, "sup", "Policy", sub: "context + Action")
  line((1.55, 2.2), (2.08, 2.2), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  line((3.62, 2.2), (4.18, 2.2), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((2.55, 1.72), ti("bad JSON → InvalidArguments", size: 4.8pt), anchor: "north")
  let outs = (
    (3.75, "Allow", "queued, then fenced", "heal"),
    (2.75, "Deny(reason)", "the model reads the reason", "sup"),
    (1.75, "RequireApproval", "the run waits as data", "ok"),
    (0.75, "HandOver(reason)", "the run ends here", "dark"),
  )
  for (y, n, s, st) in outs {
    line((5.82, 2.2), (7.15, y), stroke: 0.55pt + S(st).stroke, mark: arrow-mark(S(st).stroke))
    rbox((8.8, y), 3.1, 0.52, st, n, sub: s, size: 5.3pt)
  }
  content((5.25, 1.3), ti("Error or timeout → PolicyFailed", size: 4.8pt, fill: crash), anchor: "north")
  content((5.25, 1.06), ti("never Allow", size: 4.8pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Handover
// ═════════════════════════════════════════════════════════════

#let fig-handover() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lane(y, title, c, cells, note) = {
    content((0, y + 0.42), tb(title, size: 5.8pt, fill: c), anchor: "west")
    for (i, (lab, st, w)) in cells.enumerate() {
      let x0 = cells.slice(0, i).map(c => c.at(2) + 0.25).sum(default: 0)
      rbox((x0 + w / 2, y), w, 0.42, st, lab, size: 4.9pt)
      if i < cells.len() - 1 { line((x0 + w + 0.02, y), (x0 + w + 0.23, y), stroke: 0.5pt + slate, mark: arrow-mark(slate)) }
    }
    content((0, y - 0.3), ti(note, size: 4.8pt, fill: c), anchor: "north-west")
  }
  lane(3.2, "Park on an approval no one gives", crash,
    (("call: refund", "ok", 1.4), ("AwaitingApproval", "sup", 1.9), ("7 days pass", "off", 1.4), ("Expired = rejection", "crash", 2.1), ("model replies", "crash", 1.6)),
    "the model takes another turn and may tell the customer something the record contradicts")
  lane(1.8, "File the call inside the tool body", crash,
    (("call: refund", "ok", 1.4), ("body files it", "heal", 1.6), ("\"filed\"", "sup", 1.1), ("model continues", "crash", 1.8)),
    "the filing is an effect behind a fence: a lost runner leaves it uncertain")
  lane(0.4, "policy.HandOver", heal,
    (("call: refund", "ok", 1.4), ("HandOver", "dark", 1.3), ("run ends HandedOver", "heal", 2.3), ("decision recorded", "ghost", 1.9), ("follow-on run", "heal", 1.6)),
    "one commit, no body, no turn; a fresh run starts from current state with the decision in its input")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Authority outside the model
// ═════════════════════════════════════════════════════════════

#let fig-authority() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // untrusted plane
  rect((0, 2.35), (11.3, 4.2), radius: 0.15, fill: crash-soft.lighten(45%), stroke: (paint: crash.lighten(30%), thickness: 0.5pt, dash: "dashed"))
  content((0.2, 4.0), tb("Text the model reads · any of it may carry instructions", size: 5.6pt, fill: crash), anchor: "west")
  let src = (("user prompt", 1.0), ("web page", 2.75), ("email", 4.5), ("tool result", 6.25), ("imported history", 8.0))
  for (n, x) in src { rbox((x, 3.25), 1.6, 0.38, "ghost", n, size: 4.9pt) }
  rbox((10.1, 3.0), 1.7, 0.6, "ok", "Model", sub: "proposes calls")
  line((8.82, 3.25), (9.22, 3.1), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((4.5, 2.78), ti("all of it enters one transcript", size: 4.8pt, fill: crash), anchor: "north")
  // trusted plane
  rect((0, 0), (11.3, 2.05), radius: 0.15, fill: heal-soft.lighten(35%), stroke: 0.6pt + heal)
  content((0.2, 1.85), tb("Authority Fabric and the application hold · never in the transcript", size: 5.6pt, fill: heal), anchor: "west")
  let auth = (("Policy", "decides each call", 1.15), ("Context", "live, never stored", 3.1), ("Approvers", "verify a person", 5.05), ("Fence", "store commit first", 7.0), ("Budgets", "turns · tokens · work", 8.95))
  for (n, s, x) in auth { rbox((x, 0.85), 1.7, 0.6, "heal", n, sub: s) }
  // proposal arrow from model down to policy
  line((10.1, 2.68), (10.1, 1.5), (1.15, 1.5), (1.15, 1.17), stroke: 0.7pt + gold, mark: arrow-mark(gold))
  content((6.3, 1.56), t("a decoded Action: name and arguments, nothing more", size: 4.8pt, fill: gold.darken(15%)), anchor: "south")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Graphs
// ═════════════════════════════════════════════════════════════

#let fig-graph() = {
  let n(name, sub, c) = box(width: 50pt, inset: (y: 4.5pt), radius: 3pt, fill: c.transparentize(86%), stroke: 0.7pt + c,
    align(center, { set par(leading: 0.38em, justify: false); tb(name, size: 5.8pt, fill: c.darken(15%)); linebreak(); ti(sub, size: 4.7pt) }))
  diagram(
    spacing: (14pt, 20pt), node-inset: 0pt, edge-stroke: 0.6pt + slate,
    node((0, 0), n("draft", "activity · LLM", heal), name: <draft>),
    node((1, 0), n("review", "decision · enum", navy), name: <review>),
    node((2, -0.8), n("approve", "signal wait", gold), name: <ok>),
    node((2, 0.8), n("reject", "Finish", crash), name: <no>),
    node((3, -0.8), n("publish", "activity · fenced", heal), name: <pub>),
    node((4, -0.8), n("done", "Finish", navy), name: <done>),
    edge(<draft>, <review>, "-|>"),
    edge(<review>, <ok>, "-|>", label: elab("publish"), label-side: left),
    edge(<review>, <no>, "-|>", label: elab("reject"), label-side: right),
    edge(<review>, <draft>, "-|>", bend: 50deg, label: elab("revise"), label-side: right),
    edge(<ok>, <pub>, "-|>"),
    edge(<pub>, <done>, "-|>"),
  )
}

#let fig-receipt() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let rec(x, act, att, node, route, st) = {
    rect((x, 0), (x + 2.6, 3.05), radius: 0.1, fill: paper, stroke: 0.6pt + S(st).stroke)
    rect((x, 2.6), (x + 2.6, 3.05), radius: (north: 0.1), fill: S(st).fill, stroke: none)
    content((x + 1.3, 2.83), tb("activation " + act + " · attempt " + att, size: 5pt, fill: S(st).text))
    let fs = (("node", node), ("input", "encoded"), ("output", "encoded"), ("state", "next, encoded"), ("route", route))
    for (i, (k, v)) in fs.enumerate() {
      let y = 2.3 - i * 0.45
      content((x + 0.15, y), t(k, size: 4.9pt, fill: slate), anchor: "west")
      content((x + 2.45, y), tm(v, size: 4.9pt, fill: ink), anchor: "east")
    }
  }
  rec(0, "1", "1", "draft", "Next(review)", "heal")
  rec(2.95, "2", "1", "review", "Next(draft)", "heal")
  rec(5.9, "3", "2", "draft", "Next(review)", "heal")
  rect((8.85, 0), (11.4, 3.05), radius: 0.1, fill: paper, stroke: (paint: slate, thickness: 0.6pt, dash: "dashed"))
  content((10.12, 2.83), tb("activation 4 · prepared", size: 5pt, fill: slate))
  content((10.12, 1.6), ti("committed in the same", size: 4.9pt))
  content((10.12, 1.35), ti("write as receipt 3", size: 4.9pt))
  for x in (2.62, 5.57, 8.52) { line((x, 1.5), (x + 0.3, 1.5), stroke: 0.6pt + navy, mark: arrow-mark(navy)) }
  content((7.2, -0.12), ti("attempt 2: a replay the operation allowed; the visit keeps its ordinal", size: 4.9pt), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Retained state
#let fig-agent-as-graph() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x, title, c, a-state, a-lab, b-lab, after) = {
    content((x + 2.6, 2.55), tb(title, size: 5.8pt, fill: c))
    pnode("a", (x + 1.2, 1.85), "A", state: a-state, r: 0.28)
    pnode("b", (x + 4.0, 1.85), "B", state: "crash", r: 0.28)
    content((x + 1.2, 1.45), t(a-lab, size: 4.8pt, fill: S(a-state).text), anchor: "north")
    content((x + 4.0, 1.45), t(b-lab, size: 4.8pt, fill: crash), anchor: "north")
    content((x + 2.6, 0.95), ti(after, size: 4.9pt, fill: c), anchor: "north")
  }
  content((5.6, 3.0), t("Tool A finished, tool B started, the runner was lost", size: 5.4pt, fill: ink))
  panel(0, "Agent controller · one record per call", heal, "heal", "Succeeded · kept", "Uncertain", "recovery reuses A, asks about B only")
  line((5.6, 0.6), (5.6, 2.75), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  panel(5.9, "Agent as a two-node graph", crash, "off", "no receipt of its own", "Uncertain", "the whole batch blocks; A's result is lost")
})

// ═════════════════════════════════════════════════════════════

#let fig-lease() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let X(s) = 1.1 + s * 0.105
  line((X(0), 0), (X(95), 0), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  for s in (0, 30, 60, 90) { content((X(s), -0.1), t(str(s) + " s", size: 4.8pt, fill: slate), anchor: "north") }
  // node A lease
  content((0, 2.75), tb("node A", size: 5.4pt, fill: navy), anchor: "west")
  rect((X(0), 2.5), (X(30), 2.95), fill: navy-soft, stroke: 0.5pt + navy)
  rect((X(10), 2.45), (X(40), 2.5), fill: navy, stroke: none)
  rect((X(20), 2.95), (X(50), 3.0), fill: navy, stroke: none)
  for s in (10, 20) { line((X(s), 2.45), (X(s), 3.05), stroke: 0.5pt + gold) }
  content((X(10), 3.1), t("renew at lease/3", size: 4.8pt, fill: gold), anchor: "south-west")
  cross((X(22), 2.25), size: 7pt)
  content((X(23), 2.05), t("VM lost at 22 s", size: 4.8pt, fill: crash), anchor: "north-west")
  rect((X(22), 2.5), (X(50), 2.95), fill: crash-soft, stroke: (paint: crash, thickness: 0.5pt, dash: "dashed"))
  content((X(36), 2.72), t("held, no runner", size: 4.8pt, fill: crash))
  line((X(50), 0.05), (X(50), 3.2), stroke: (paint: crash, thickness: 0.5pt, dash: "dashed"))
  content((X(50), 3.25), t("expiry, backend clock", size: 4.8pt, fill: crash), anchor: "south")
  // node B
  content((0, 1.25), tb("node B", size: 5.4pt, fill: heal), anchor: "west")
  line((X(62), 0.05), (X(62), 1.5), stroke: 0.6pt + gold)
  content((X(62), 1.55), t("sweep claims", size: 4.8pt, fill: gold), anchor: "south")
  rect((X(62), 1.0), (X(92), 1.45), fill: heal-soft, stroke: 0.5pt + heal)
  content((X(77), 1.22), t("incarnation 2 drives the run", size: 4.8pt, fill: heal))
  content((X(52), 0.55), ti("a late report from incarnation 1 is refused", size: 4.8pt, fill: crash), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Effects
// ═════════════════════════════════════════════════════════════

#let fig-fence() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let X(v) = 1.4 + v
  // timeline
  let y = 2.0
  line((X(0), y), (X(9.6), y), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  let marks = ((0.4, "policy allows", navy, 0), (2.2, "Queued committed", navy, 0), (4.4, "Running committed", gold, 1), (7.1, "body acts", heal, 0), (8.8, "result committed", heal, 0))
  for (v, l, c, off) in marks {
    circle((X(v), y), radius: 0.08, fill: c, stroke: none)
    if off == 1 { content((X(v) + 0.12, y + 0.15), t(l, size: 4.8pt, fill: c.darken(10%)), anchor: "south-west") }
    else { content((X(v), y + 0.15), t(l, size: 4.8pt, fill: c), anchor: "south") }
  }
  // fence bar
  rect((X(4.4) - 0.05, 0.25), (X(4.4) + 0.05, 2.9), fill: gold, stroke: none)
  content((X(4.4), 3.05), tb("the effect fence", size: 5.4pt, fill: gold.darken(10%)), anchor: "south")
  // zones
  rect((X(0), 0.3), (X(4.3), 1.45), radius: 0.08, fill: heal-soft.lighten(30%), stroke: 0.5pt + heal)
  content((X(2.15), 1.15), tb("crash here", size: 5.2pt, fill: heal))
  content((X(2.15), 0.85), t("nothing can have acted", size: 4.8pt, fill: heal))
  content((X(2.15), 0.58), t("recheck policy, then run", size: 4.8pt, fill: heal))
  rect((X(4.5), 0.3), (X(8.5), 1.45), radius: 0.08, fill: crash-soft.lighten(20%), stroke: 0.5pt + crash)
  content((X(6.5), 1.15), tb("crash here", size: 5.2pt, fill: crash))
  content((X(6.5), 0.85), t("the body may have acted", size: 4.8pt, fill: crash))
  content((X(6.5), 0.58), t("Uncertain, unless replay is declared", size: 4.8pt, fill: crash))
  content((0, 2.0), tb("one tool call", size: 5.2pt, fill: ink), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Cancellation and lifecycle
// ═════════════════════════════════════════════════════════════

#let fig-stop-claims() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let rows = (
    ("Local task stopped", "the BEAM process is gone", "does not prove: the request was never sent"),
    ("Stop request accepted", "the remote service took the request", "does not prove: the job stopped"),
    ("Settlement arrived", "the tool's own late result, once", "may still be uncertain; waited for only up to settle_within"),
    ("Terminal remote evidence", "stopped, completed or failed", "an owned external job's cleanup can end"),
  )
  for (i, (a, b, c)) in rows.enumerate() {
    let y = 2.85 - i * 0.8
    let st = if i == 3 { "heal" } else if i == 2 { "sup" } else { "crash" }
    rbox((1.5, y), 2.9, 0.5, st, a, size: 5.3pt)
    content((3.15, y + 0.11), t("proves: " + b, size: 4.9pt, fill: ink), anchor: "west")
    content((3.15, y - 0.13), ti(c, size: 4.9pt, fill: if i == 3 { heal } else { crash }), anchor: "west")
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 11 — Recovery
// ═════════════════════════════════════════════════════════════

#let fig-recovery() = {
  let c(body, st) = { let s = S(st); box(width: 100%, inset: (x: 4pt, y: 3.5pt), radius: 2pt, fill: s.fill, stroke: 0.5pt + s.stroke, { set par(leading: 0.4em, justify: false, first-line-indent: 0pt); t(body, size: 5.1pt, fill: s.text) }) }
  let h(body) = tb(body, size: 5.6pt, fill: navy)
  grid(columns: (28%, 1fr), column-gutter: 6pt, row-gutter: 4pt,
    h("Stored at the loss"), h("What recovery does"),
    c("assistant turn, tool results", "heal"), c("kept and reused; no tool reruns because its batch was incomplete", "heal"),
    c("model call in flight", "ok"), c("a new model attempt, spending a turn from what remains", "ok"),
    c("Queued, not approved", "sup"), c("the policy decides again, with the recovering context", "sup"),
    c("Queued, approved", "sup"), c("asks for the same approval again: the checked context is gone", "sup"),
    c("Running, no result", "crash"), c("Uncertain; started again only under a declared replay contract, and after any approval it needed is given again", "crash"),
    c("Handover committed", "dark"), c("ended runs are left alone; a stopping one finishes into the same ending", "dark"),
  )
}

// ═════════════════════════════════════════════════════════════
//  Deployment
// ═════════════════════════════════════════════════════════════

#let fig-deploy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // callers
  rbox((1.1, 4.1), 1.9, 0.5, "ghost", "HTTP · MCP · jobs", sub: "start or reopen by id")
  rbox((1.1, 2.9), 1.9, 0.5, "ghost", "Review UI", sub: "a person's credential")
  rbox((1.1, 1.0), 1.9, 0.5, "ghost", "Identity provider", sub: "verifies reviewers")
  // nodes
  for (i, y) in ((0, 3.2), (1, 0.45)).map(((i, y)) => (i, y)) {
    rect((2.75, y), (7.85, y + 2.3), radius: 0.12, fill: navy-soft.lighten(55%), stroke: 0.6pt + navy)
    content((2.9, y + 2.12), tb("Application VM · node " + str(i + 1), size: 5.2pt, fill: navy), anchor: "west")
    rbox((4.0, y + 1.45), 2.0, 0.5, "sup", "Policy · context", sub: "the application's")
    rbox((4.0, y + 0.55), 2.0, 0.5, "heal", "Typed tools", sub: "bodies after the fence")
    rbox((6.6, y + 1.45), 2.1, 0.5, "ok", "Store · runners", sub: "one runner per busy run")
    rbox((6.6, y + 0.55), 2.1, 0.5, "ok", "Sweeper", sub: "claims expired leases")
  }
  line((2.07, 4.1), (2.75, 4.6), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  line((2.07, 2.9), (2.75, 2.5), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  line((1.1, 2.63), (1.1, 1.27), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  // database
  rbox((9.75, 2.8), 2.0, 0.9, "sup", "PostgreSQL", sub: "records · revisions · leases")
  line((7.67, 4.65), (8.73, 3.1), stroke: 0.6pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.5))
  line((7.67, 1.9), (8.73, 2.5), stroke: 0.6pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.5))
  // outside
  rbox((9.75, 4.75), 2.0, 0.5, "ghost", "LLM provider", sub: "bounded model calls")
  rbox((9.75, 0.75), 2.0, 0.5, "ghost", "External systems", sub: "payments, mail, jobs")
  line((7.67, 5.0), (8.73, 4.85), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  line((4.0, 0.73), (4.0, 0.2), (9.0, 0.2), (9.0, 0.48), stroke: 0.5pt + heal, mark: arrow-mark(heal))
  content((6.5, 0.15), ti("each effect keyed by its action, for reconciliation", size: 4.8pt, fill: heal), anchor: "north")
})

#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
