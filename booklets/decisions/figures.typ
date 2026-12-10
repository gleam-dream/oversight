// ─────────────────────────────────────────────────────────────
//  Figures for the Decisions booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local primitives ─────────────────────────────────────────

// A labelled box centred at pos, with an optional second line
#let bx(name, pos, w, h, title, sub: none, state: "ok", size: 5.4pt, subsize: 4.8pt) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: 0.07,
    fill: s.fill, stroke: stk(state), name: name)
  if sub == none {
    content(pos, tb(title, size: size, fill: s.text))
  } else {
    content((x, y + 0.09), tb(title, size: size, fill: s.text))
    content((x, y - 0.12), ti(sub, size: subsize, fill: s.text))
  }
}

// An arrow between two points
#let arr(a, b, c: slate, w: 0.6pt, dash: none) = {
  import cetz.draw: *
  let st = if dash == none { w + c } else { (paint: c, thickness: w, dash: dash) }
  line(a, b, stroke: st, mark: arrow-mark(c))
}

// A numbered step badge
#let badge(pos, n, c: gold) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: c, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

// A cross marking a failure
#let cross(pos, c: crash, size: 8pt) = {
  import cetz.draw: *
  content(pos, tb("×", size: size, fill: c))
}

// Small text helpers
#let lab(pos, body, anchor: "center", fill: slate, size: 4.8pt) = {
  let b = t(body, size: size, fill: fill)
  cetz.draw.content(pos, b, anchor: anchor)
}
#let ilab(pos, body, anchor: "center", fill: slate, size: 4.8pt) = {
  let b = ti(body, size: size, fill: fill)
  cetz.draw.content(pos, b, anchor: anchor)
}
#let mlab(pos, body, anchor: "center", fill: navy, size: 4.8pt) = {
  let b = tm(body, size: size, fill: fill)
  cetz.draw.content(pos, b, anchor: anchor)
}

// A lifeline lane header and dashed line, for sequence figures
#let lane(x, top, bottom, name, sub: none, state: "ok", w: 1.6) = {
  import cetz.draw: *
  bx("lane-" + name, (x, top), w, 0.48, name, sub: sub, state: state)
  line((x, top - 0.24), (x, bottom), stroke: (paint: slate.lighten(30%), thickness: 0.5pt, dash: "dashed"))
}

// A message between lanes at height y
#let msg(x1, x2, y, body, c: navy, dash: none, above: true, mono: true) = {
  import cetz.draw: *
  let st = if dash == none { 0.6pt + c } else { (paint: c, thickness: 0.6pt, dash: dash) }
  line((x1, y), (x2, y), stroke: st, mark: arrow-mark(c))
  let mid = ((x1 + x2) / 2, y + if above { 0.1 } else { -0.1 })
  let anc = if above { "south" } else { "north" }
  if mono { content(mid, tm(body, size: 4.8pt, fill: c), anchor: anc) }
  else { content(mid, t(body, size: 4.8pt, fill: c), anchor: anc) }
}

// ═════════════════════════════════════════════════════════════
//  COVER ART: a ledger of entries, one of them released once
// ═════════════════════════════════════════════════════════════
#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  for i in range(110) {
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let x = calc.rem(seed, 1520) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let y = calc.rem(seed, 1300) / 10
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let r = 0.1 + calc.rem(seed, 25) / 100
    circle((x, y), radius: r, fill: paper.transparentize(60% + calc.rem(i, 4) * 9%), stroke: none)
  }
  // The ledger: a column of entries
  let kinds = ("recommended", "policy_applied", "opened", "decided", "released", "effected")
  for (i, k) in kinds.enumerate() {
    let y = 106 - i * 11
    let released = k == "released"
    let c = if released { gold } else { rgb("#9fb6d4") }
    rect((38, y - 3.6), (114, y + 3.6), radius: 1.2,
      fill: c.transparentize(if released { 20% } else { 82% }),
      stroke: 0.4pt + c.transparentize(30%))
    content((44, y), text(font: mono, size: 7pt, fill: if released { rgb("#121d2e") } else { rgb("#c9d6e8") }, str(i + 1)))
    content((50, y), anchor: "west",
      text(font: mono, size: 8pt, fill: if released { rgb("#121d2e") } else { rgb("#c9d6e8") }, k))
    if i < kinds.len() - 1 {
      line((76, y - 3.6), (76, y - 7.4), stroke: 0.4pt + gold.transparentize(50%))
    }
  }
  // a single gate beside the released entry
  let gy = 106 - 4 * 11
  line((114, gy), (130, gy), stroke: 0.9pt + gold, mark: (end: "stealth", fill: gold, scale: 0.7))
  circle((134, gy), radius: 3.2, fill: gold, stroke: none)
  content((134, gy), text(font: sans-semi, size: 6pt, fill: rgb("#121d2e"), "1"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — The decision point
// ═════════════════════════════════════════════════════════════

#let fig-point() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let y = 2.3
  let H = 0.7
  bx("trig", (0.65, y), 1.25, H, "Trigger", sub: "message, line", state: "ghost", subsize: 4.8pt)
  bx("rec", (2.38, y), 1.62, H, "Recommender", sub: "model · rule · agent", subsize: 4.8pt)
  bx("pol", (4.13, y), 1.36, H, "Policy", sub: "versioned data", state: "sup", subsize: 4.8pt)
  bx("per", (6.22, y + 1.0), 1.95, H, "Validator", sub: "approve · reject · correct", subsize: 4.8pt)
  bx("pro", (6.22, y - 1.0), 1.95, H, "No person", sub: "proceed · sample · hold", state: "ghost", subsize: 4.8pt)
  bx("tool", (8.4, y), 1.8, H, "Gated tool", sub: "guard · check · execute", state: "heal", subsize: 4.8pt)
  bx("world", (10.27, y), 1.42, H, "The world", sub: "refund · reply", state: "dark", subsize: 4.8pt)
  arr("trig.east", "rec.west")
  arr("rec.east", "pol.west")
  arr((4.81, y + 0.12), "per.west", c: navy)
  arr((4.81, y - 0.12), "pro.west", c: slate)
  lab((4.95, y + 0.75), "Ask", fill: navy, anchor: "east")
  lab((4.95, y - 0.75), "Proceed", fill: slate, anchor: "east")
  arr("per.east", (7.48, y + 0.14), c: navy)
  arr("pro.east", (7.48, y - 0.14), c: slate)
  arr("tool.east", "world.west", c: heal, w: 0.9pt)
  lab((10.27, y + 0.42), "reached at most once", fill: heal, anchor: "south", size: 4.8pt)
  // the record
  rect((0.05, 0.0), (11.0, 0.55), radius: 0.08, fill: gold-soft.lighten(35%), stroke: 0.6pt + gold)
  content((0.2, 0.275), tb("The record", fill: gold, size: 5.4pt), anchor: "west")
  content((1.35, 0.275), tm("expected · recommended · policy_applied · opened · decided · released · effected · assessed", size: 4.8pt, fill: ink), anchor: "west")
  for x in (0.65, 2.38, 4.13, 8.4) {
    line((x, y - H / 2), (x, 0.58), stroke: (paint: gold, thickness: 0.4pt, dash: "dotted"))
  }
  line((6.22, y - 1.0 - H / 2), (6.22, 0.58), stroke: (paint: gold, thickness: 0.4pt, dash: "dotted"))
  ilab((5.5, -0.22), "every step appends to one occurrence's record, inside the caller's transaction", fill: gold.darken(15%))
})

#let fig-ladder() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((2.55, 4.15), tb("Sheridan's scale (levels 4–9)", size: 6pt, fill: navy))
  content((8.35, 4.15), tb("What a Decisions policy says", size: 6pt, fill: heal))
  let rows = (
    ("4", "suggests one", "Ask(eligible)", "a card is shown; nothing happens without a verdict"),
    ("5", "executes that suggestion if the human approves", "Ask + decide(Approve)", "release runs in the verdict's own transaction"),
    ("6", "allows the human a restricted time to veto before automatic execution", "Proceed(Never, Some(hold))", "held; withdraw_as until the hold ends"),
    ("7", "executes automatically, then necessarily informs humans", "Proceed(PerCent(n), None)", "released; n in 100 sampled for review; no one is notified"),
    ("8–9", "informs after execution only if asked, or if it decides to", "Proceed(Never, None)", "released; the record answers when asked"),
  )
  for (i, (lvl, desc, code, note)) in rows.enumerate() {
    let y = 3.55 - i * 0.82
    rect((0.0, y - 0.32), (5.1, y + 0.32), radius: 0.06, fill: navy-soft.lighten(40%), stroke: 0.5pt + navy.lighten(30%))
    circle((0.34, y), radius: 0.2, fill: navy, stroke: none)
    content((0.34, y), tb(lvl, size: 4.8pt, fill: paper))
    content((0.65, y), anchor: "west", box(width: 4.3cm, {
      set par(justify: false, leading: 0.4em, first-line-indent: 0pt)
      t(desc, size: 5pt, fill: ink)
    }))
    line((5.15, y), (5.65, y), stroke: 0.6pt + gold, mark: arrow-mark(gold))
    rect((5.7, y - 0.32), (11.0, y + 0.32), radius: 0.06, fill: heal-soft.lighten(30%), stroke: 0.5pt + heal)
    content((5.85, y + 0.1), tm(code, size: 5pt, fill: heal.darken(25%)), anchor: "west")
    content((5.85, y - 0.15), ti(note, size: 4.8pt, fill: slate), anchor: "west")
  }
  ilab((5.5, -0.35), "every rung writes the same record; moving between rungs is publishing a new policy version", fill: gold.darken(15%))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — A record, not a process
// ═════════════════════════════════════════════════════════════

#let fig-ledger() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let entries = (
    ("expected", "within 1h, 3 tries"),
    ("recommended", "80.00 by agent v3"),
    ("policy_applied", "v1: Ask finance"),
    ("opened", "by bia, seen 3"),
    ("decided", "Correct 60.00"),
    ("released", "key release:…"),
    ("effected", "Performed(receipt)"),
  )
  let statuses = ("Pending", "Recommended", "Awaiting", "Awaiting", "Accepted", "Released", "Released")
  let st-state = ("ghost", "ok", "sup", "sup", "ghost", "heal", "heal")
  let dx = 1.57
  let hw = 0.74
  for (i, (kind, detail)) in entries.enumerate() {
    let x = 0.8 + i * dx
    rect((x - hw, 1.05), (x + hw, 1.75), radius: 0.06, fill: paper, stroke: 0.6pt + navy)
    circle((x - hw, 1.75), radius: 0.12, fill: navy, stroke: none)
    content((x - hw, 1.75), tb(str(i + 1), size: 4.8pt, fill: paper))
    content((x, 1.52), tm(kind, size: 4.8pt), anchor: "center")
    content((x, 1.25), ti(detail, size: 4.8pt), anchor: "center")
    // status after this entry
    let s = S(st-state.at(i))
    rect((x - 0.68, 2.35), (x + 0.68, 2.75), radius: 0.2, fill: s.fill, stroke: stk(st-state.at(i), w: 0.5pt))
    content((x, 2.55), tb(statuses.at(i), size: 4.8pt, fill: s.text))
    line((x, 1.78), (x, 2.32), stroke: 0.45pt + slate.lighten(20%), mark: arrow-mark(slate))
  }
  content((0.0, 3.05), tb("status = fold(entries)", size: 5.4pt, fill: navy), anchor: "west")
  content((5.75, 3.05), ti("each arrow is apply(occurrence, entry)", size: 4.8pt), anchor: "west")
  // as-known-at cut
  let xc = 0.8 + 3.5 * dx
  line((xc, 0.55), (xc, 3.2), stroke: (paint: crash, thickness: 0.7pt, dash: "dashed"))
  content((xc, 0.42), tb("as known at T", size: 5pt, fill: crash), anchor: "north")
  rect((0.12, 0.62), (xc - 0.06, 0.92), radius: 0.05, fill: crash-soft.lighten(30%), stroke: none)
  content(((0.12 + xc) / 2, 0.77), t("a prefix of the record: folding it gives Awaiting", size: 4.8pt, fill: crash), anchor: "center")
  rect((xc + 0.06, 0.62), (11.0, 0.92), radius: 0.05, fill: mist.lighten(20%), stroke: none)
  content(((xc + 11.0) / 2, 0.77), t("appended later; nothing before T changes", size: 4.8pt, fill: slate), anchor: "center")
})


// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — The lifecycle
// ═════════════════════════════════════════════════════════════

#let fig-lifecycle() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let W = 1.45
  let H = 0.44
  bx("pend", (0.7, 3.0), 1.2, H, "pending", state: "ghost")
  bx("rec", (3.0, 3.0), W, H, "recommended")
  bx("await", (5.3, 4.4), W, H, "awaiting", state: "sup")
  bx("acc", (5.3, 3.0), W, H, "accepted", state: "ghost")
  bx("held", (7.8, 1.6), W, H, "held", state: "sup")
  bx("rej", (8.4, 5.25), W, H, "rejected", state: "crash")
  bx("rel", (10.25, 4.3), W, H, "released", state: "heal")
  bx("ref", (10.25, 2.95), W, H, "refused", state: "crash")
  bx("wd", (10.25, 1.6), W, H, "withdrawn", state: "off")
  bx("exp", (4.1, 0.35), W, H, "expired", state: "off")
  let L(pos, body, anchor, c) = lab(pos, body, anchor: anchor, fill: c, size: 4.8pt)
  arr("pend.east", "rec.west")
  L((1.74, 3.1), "recommend", "south", slate)
  arr("rec.north", "await.west", c: navy)
  L((3.95, 4.14), "policy asks", "east", navy)
  line((2.82, 3.22), (2.82, 5.3), (7.67, 5.3), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  L((3.0, 5.24), "policy denies", "north-west", crash)
  arr("rec.east", "acc.west", c: slate)
  L((4.15, 3.08), "proceeds", "south", slate)
  arr("await.south", "acc.north", c: navy)
  L((5.4, 3.7), "enough approvals", "west", navy)
  arr("await.east", "rej.west", c: crash)
  L((6.9, 4.65), "reject", "north-west", crash)
  arc((5.3, 4.62), start: 200deg, stop: -20deg, radius: 0.2, anchor: "origin", stroke: 0.5pt + navy, mark: arrow-mark(navy))
  L((5.3, 4.92), "approval short of the count", "south", navy)
  // consult loop on recommended
  arc((2.55, 3.22), start: 200deg, stop: -20deg, radius: 0.17, anchor: "origin", stroke: 0.5pt + slate, mark: arrow-mark(slate))
  L((2.35, 3.5), "consults another point", "south-east", slate)
  arr((6.03, 3.1), "rel.west", c: heal)
  L((8.3, 4.15), "guard, check and tool allow", "south-east", heal)
  arr((6.03, 2.95), "ref.west", c: crash)
  L((7.3, 2.9), "a refusal, nobody waiting", "north", crash)
  arr("acc.south", "held.west", c: gold)
  L((6.2, 2.15), "a hold", "east", gold)
  arr((8.4, 1.82), (9.75, 4.08), c: heal)
  arr((8.53, 1.72), (9.52, 2.8), c: crash)
  arr("held.east", "wd.west", c: slate)
  L((9.03, 1.52), "withdraw", "north", slate)
  // expiry
  arr("pend.south", (3.38, 0.5), c: slate)
  arr("rec.south", (3.8, 0.57), c: slate)
  arr((4.75, 4.18), (4.35, 0.57), c: slate)
  arr("held.south", "exp.east", c: slate)
  L((1.95, 1.65), "deadline, supersession,", "east", slate)
  L((1.95, 1.45), "abandon or give-up", "east", slate)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Policy as data
// ═════════════════════════════════════════════════════════════

#let fig-unknown() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // header: the policy
  rect((0.0, 3.55), (11.0, 4.25), radius: 0.07, fill: gold-soft.lighten(30%), stroke: 0.6pt + gold)
  content((0.15, 4.05), tb("Policy v4", size: 5.4pt, fill: gold.darken(10%)), anchor: "west")
  content((1.35, 4.05), tm("R1  When(at_least(risk, 0.5), Ask(AnyoneHolding(\"risk\")))", size: 4.9pt, fill: ink), anchor: "west")
  content((1.35, 3.75), tm("R2  When(Always, Proceed(Never, None))        otherwise: AnyoneHolding(\"risk\")", size: 4.9pt, fill: ink), anchor: "west")
  // columns
  let cx = (2.7, 4.7, 6.7, 9.3)
  content((cx.at(0), 3.25), tb("risk fact", size: 5pt, fill: navy))
  content((cx.at(1), 3.25), tb("R1", size: 5pt, fill: navy))
  content((cx.at(2), 3.25), tb("R2", size: 5pt, fill: navy))
  content((cx.at(3), 3.25), tb("answer", size: 5pt, fill: navy))
  let mark(pos, v) = {
    let (sym, c) = if v == "T" { ("true", heal) } else if v == "F" { ("false", slate) } else if v == "U" { ("unknown", gold) } else if v == "-" { ("not read", slate) } else { (v, slate) }
    rect((pos.at(0) - 0.55, pos.at(1) - 0.17), (pos.at(0) + 0.55, pos.at(1) + 0.17), radius: 0.17,
      fill: c.transparentize(85%), stroke: 0.4pt + c)
    content(pos, t(sym, size: 4.8pt, fill: c.darken(10%)))
  }
  let rows = (
    ("A", "0.7", "T", "-", "Ask risk", "ok"),
    ("B", "0.2", "F", "T", "Proceed", "heal"),
    ("C", "absent", "U", "-", "Ask risk (otherwise)", "sup"),
  )
  for (i, (n, f, r1, r2, ans, st)) in rows.enumerate() {
    let y = 2.75 - i * 0.6
    content((0.3, y), tb(n, size: 5.4pt, fill: navy))
    content((cx.at(0), y), tm(f, size: 5pt))
    mark((cx.at(1), y), r1)
    mark((cx.at(2), y), r2)
    let s = S(st)
    rect((cx.at(3) - 1.3, y - 0.18), (cx.at(3) + 1.3, y + 0.18), radius: 0.05, fill: s.fill, stroke: stk(st, w: 0.5pt))
    content((cx.at(3), y), tb(ans, size: 4.8pt, fill: s.text))
  }
  // the old behaviour
  let y = 0.85
  line((0.0, 1.3), (11.0, 1.3), stroke: (paint: mist.darken(15%), thickness: 0.4pt, dash: "dotted"))
  content((0.3, y), tb("C", size: 5.4pt, fill: crash))
  content((cx.at(0), y), tm("absent", size: 5pt))
  mark((cx.at(1), y), "F")
  mark((cx.at(2), y), "T")
  rect((cx.at(3) - 1.3, y - 0.18), (cx.at(3) + 1.3, y + 0.18), radius: 0.05, fill: crash-soft, stroke: 0.5pt + crash)
  content((cx.at(3), y), tb("Proceed: no person", size: 4.8pt, fill: crash))
  content((0.0, 0.4), ti("the naive reading: an absent fact makes R1 merely false, and evaluation falls through to R2", size: 4.8pt, fill: crash), anchor: "west")
  content((0.0, 0.12), ti("fail-safe: an unknown condition stops the reading and asks a person, as XACML's first-applicable halts on an error", size: 4.8pt, fill: heal), anchor: "west")
})

#let fig-timeline() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.6
  let x1 = 10.6
  let X(h) = x0 + h / 26.0 * (x1 - x0)
  let y = 1.6
  line((x0, y), (x1, y), stroke: 0.7pt + slate, mark: arrow-mark(slate))
  for (h, l) in ((0, "0 h"), (4, "4 h"), (24, "24 h")) {
    line((X(h), y - 0.08), (X(h), y + 0.08), stroke: 0.6pt + slate)
    content((X(h), y - 0.14), t(l, size: 4.8pt, fill: slate), anchor: "north")
  }
  // steps
  let step(h, top, body, c) = {
    line((X(h), y + 0.1), (X(h), top - 0.25), stroke: 0.5pt + c)
    rect((X(h) - 0.08, top - 0.25), (X(h) + 2.9, top + 0.25), radius: 0.05, fill: c.transparentize(85%), stroke: 0.5pt + c)
    content((X(h) + 0.04, top), tm(body, size: 4.8pt, fill: c.darken(20%)), anchor: "west")
  }
  step(0, 3.35, "Ask(Several(2, SomeoneElseHolding(\"finance\")))", navy)
  step(4, 2.6, "Ask(Several(2, Either([finance, managers])))", gold)
  rect((X(24) - 1.35, 2.35), (X(24) + 0.35, 2.85), radius: 0.05, fill: mist, stroke: 0.5pt + slate)
  content((X(24) - 0.5, 2.6), tm("expired", size: 4.8pt, fill: slate))
  line((X(24), y + 0.1), (X(24), 2.35), stroke: 0.5pt + slate)
  // wake-up deliveries
  let wake(h, label, c, anchor) = {
    let p = (X(h), y - 0.02)
    circle(p, radius: 0.09, fill: c, stroke: none)
    line(p, (X(h), y - 0.42), stroke: 0.4pt + c)
    content((X(h), y - 0.45), t(label, size: 4.8pt, fill: c), anchor: anchor)
  }
  wake(3.4, "early wake-up: NotDue(4 h), snoozed", crash, "north-east")
  wake(6, "late wake-up: applies the 4 h step", heal, "north-west")
  wake(25.2, "the expiry wake-up arrives", slate, "north-east")
  // a verdict after the deadline
  let vx = X(24.6)
  line((vx, y + 1.95), (vx, y + 0.15), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"), mark: arrow-mark(crash))
  content((vx - 0.1, y + 1.85), t("a verdict at 24.6 h:", size: 4.8pt, fill: crash), anchor: "east")
  content((vx - 0.1, y + 1.65), t("NotAwaiting, by the store clock", size: 4.8pt, fill: crash), anchor: "east")
  content((5.6, 0.05), ti("the policy's timeline is fixed on the record when it is applied; a wake-up only prompts the desk to look", size: 4.8pt), anchor: "center")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Who may decide
// ═════════════════════════════════════════════════════════════

#let fig-either() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0.0, 3.6), tm("Either([Several(2, AnyoneHolding(\"finance\")), AnyoneHolding(\"head_of_finance\")])", size: 5pt), anchor: "west")
  let cx = (2.2, 5.6, 7.7, 9.8)
  content((cx.at(0), 3.15), tb("approvals so far (sets held)", size: 5pt, fill: navy))
  content((cx.at(1), 3.15), tb("two from finance", size: 5pt, fill: navy))
  content((cx.at(2), 3.15), tb("one senior", size: 5pt, fill: navy))
  content((cx.at(3), 3.15), tb("accepted?", size: 5pt, fill: navy))
  let chip(pos, body, c) = {
    rect((pos.at(0) - 0.62, pos.at(1) - 0.16), (pos.at(0) + 0.62, pos.at(1) + 0.16), radius: 0.16, fill: c.transparentize(85%), stroke: 0.4pt + c)
    content(pos, t(body, size: 4.8pt, fill: c.darken(15%)))
  }
  let yes(pos) = chip(pos, "met", heal)
  let no(pos, body) = chip(pos, body, slate)
  let rows = (
    (("bia · finance",), "1 of 2", false, "no", false),
    (("bia · finance", "felipe · finance"), "2 of 2", false, "yes", true),
    (("lia · head",), "0 of 2", true, "yes", true),
  )
  for (i, (apps, count, senior, acc, ok)) in rows.enumerate() {
    let y = 2.65 - i * 0.62
    for (j, a) in apps.enumerate() {
      chip((cx.at(0) - 0.68 + j * 1.36, y), a, navy)
    }
    if count == "2 of 2" { yes((cx.at(1), y)) } else { no((cx.at(1), y), count) }
    if senior { yes((cx.at(2), y)) } else { no((cx.at(2), y), "no") }
    let st = if ok { "heal" } else { "sup" }
    let s = S(st)
    rect((cx.at(3) - 0.6, y - 0.18), (cx.at(3) + 0.6, y + 0.18), radius: 0.05, fill: s.fill, stroke: stk(st, w: 0.5pt))
    content((cx.at(3), y), tb(if ok { "accepted" } else { "awaits" }, size: 4.8pt, fill: s.text))
  }
  line((0.0, 0.95), (11.0, 0.95), stroke: (paint: mist.darken(15%), thickness: 0.4pt, dash: "dotted"))
  let y = 0.6
  chip((cx.at(0) - 0.6, y), "bia · finance", crash)
  content((cx.at(1), y), ti("asked an Either for one approval", size: 4.8pt, fill: crash))
  rect((cx.at(3) - 0.6, y - 0.18), (cx.at(3) + 0.6, y + 0.18), radius: 0.05, fill: crash-soft, stroke: 0.5pt + crash)
  content((cx.at(3), y), tb("accepted", size: 4.8pt, fill: crash))
  content((0.0, 0.12), ti("the naive reading counts approvals across alternatives: the fewest any alternative needs, so one finance approval is enough", size: 4.8pt, fill: crash), anchor: "west")
})

#let fig-stale() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let xa = 1.0
  let xb = 3.6
  let xd = 6.6
  lane(xa, 4.6, 0.25, "Ana", sub: "finance", state: "ok")
  lane(xb, 4.6, 0.25, "Bia", sub: "finance", state: "ok")
  lane(xd, 4.6, 0.25, "The record", sub: "Several(2, finance)", state: "sup", w: 1.9)
  msg(xa, xd, 3.95, "open → opened #3, output 100")
  msg(xb, xd, 3.45, "open → opened #4, output 100")
  msg(xb, xd, 2.95, "decide(Correct 999): #5")
  content((xd + 0.25, 2.95), t("999 stands; approvals of 100 stop counting", size: 4.8pt, fill: gold.darken(10%)), anchor: "west")
  msg(xa, xd, 2.35, "decide(Approve) on card seen #3", c: crash)
  // two outcomes
  rect((xd + 0.2, 2.05), (11.0, 2.62), radius: 0.05, fill: paper, stroke: 0.5pt + slate)
  content((xd + 0.3, 2.47), t("naive: it counts, and 999 is released unseen", size: 4.8pt, fill: crash), anchor: "west")
  content((xd + 0.3, 2.2), t("bound to its showing: refused, OutputChanged", size: 4.8pt, fill: heal), anchor: "west")
  msg(xa, xd, 1.55, "open again → opened #6, output 999", c: heal)
  msg(xa, xd, 1.05, "decide(Approve) on #6 → counts for 999", c: heal)
  content((xd + 0.25, 1.05), t("with Bia's correction, two approvals of 999: accepted", size: 4.8pt, fill: heal), anchor: "west")
})


// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Release at most once
// ═════════════════════════════════════════════════════════════

#let fig-release-tx() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // outer transaction
  rect((0.0, 0.0), (11.0, 4.3), radius: 0.12, fill: navy-soft.lighten(55%), stroke: 0.8pt + navy)
  content((0.2, 4.08), tb("The verdict's transaction · opened by the caller", size: 5.6pt, fill: navy), anchor: "west")
  // steps
  let s1 = (1.0, 3.25)
  bx("lock", s1, 1.55, 0.6, "load + lock", sub: "even if absent", state: "ok")
  padlock((0.32, 3.55))
  bx("clock", (2.85, 3.25), 1.55, 0.6, "store clock", sub: "read after the lock", state: "ok")
  bx("check", (4.7, 3.25), 1.55, 0.6, "checks", sub: "showing · eligibility", state: "ok")
  bx("fold", (6.55, 3.25), 1.55, 0.6, "quorum met", sub: "fold says accepted", state: "ok")
  arr("lock.east", "clock.west")
  arr("clock.east", "check.west")
  arr("check.east", "fold.west")
  // savepoint
  rect((0.3, 0.95), (7.5, 2.55), radius: 0.1, fill: gold-soft.lighten(35%), stroke: (paint: gold, thickness: 0.7pt, dash: "dashed"))
  content((0.45, 2.38), tb("Savepoint around the tool", size: 5.2pt, fill: gold.darken(10%)), anchor: "west")
  bx("guard", (1.55, 1.6), 1.85, 0.72, "guard", sub: "Subject → evidence", state: "ghost")
  bx("rc", (3.9, 1.6), 1.85, 0.72, "release check", sub: "ToRelease → evidence", state: "ghost")
  bx("ex", (6.25, 1.6), 1.85, 0.72, "executor", sub: "Released → writes", state: "heal")
  arr("guard.east", "rc.west")
  arr("rc.east", "ex.west")
  line("fold.south", (6.55, 2.58), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((3.9, 1.08), ti("any Stop rolls back to the savepoint: nothing the tool wrote is kept", size: 4.8pt, fill: gold.darken(15%)))
  // appends
  rect((7.72, 0.95), (10.98, 3.6), radius: 0.08, fill: paper, stroke: 0.6pt + navy)
  content((9.35, 3.4), tb("appended together", size: 5.2pt, fill: navy))
  let items = ("decided (seen, holds)", "released (key, tool, relied)", "head", "schedule wake-ups", "settlement notice")
  for (i, it) in items.enumerate() {
    content((7.82, 3.05 - i * 0.42), tm(it, size: 4.8pt), anchor: "west")
  }
  line((7.52, 1.6), (7.7, 1.6), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  // commit
  rect((3.3, 0.18), (7.7, 0.68), radius: 0.25, fill: heal, stroke: none)
  content((5.5, 0.43), tb("one commit: the refund, the verdict and the release", size: 5.2pt, fill: paper))
})



#let fig-outside() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let xs = 1.1
  let xw = 4.9
  let xp = 9.6
  lane(xs, 5.0, 0.2, "Desk + store", sub: "verdict's transaction", state: "ok", w: 1.9)
  lane(xw, 5.0, 0.2, "Worker", sub: "after the commit", state: "sup", w: 1.6)
  lane(xp, 5.0, 0.2, "Provider", sub: "outside the database", state: "dark", w: 1.8)
  rect((xs - 0.95, 4.05), (xs + 0.95, 4.5), radius: 0.05, fill: heal-soft, stroke: 0.5pt + heal)
  content((xs, 4.36), t("released + instruction", size: 4.8pt, fill: heal.darken(15%)))
  content((xs, 4.16), t("one commit", size: 4.8pt, fill: heal.darken(15%)))
  msg(xs, xw, 3.75, "instruction:release:<occurrence>")
  msg(xw, xp, 3.25, "refund · Idempotency-Key: release:<occ>")
  cross((xp - 0.3, 2.85), size: 8pt)
  msg(xp, xw, 2.85, "no answer within 10 s", c: crash, dash: "dashed", mono: false)
  msg(xw, xs, 2.35, "report(Uncertain(\"no answer\"))", c: gold)
  content((xs + 0.15, 2.0), t("account: Done, effect unknown", size: 4.8pt, fill: gold.darken(15%)), anchor: "west")
  msg(xw, xp, 1.55, "look up by release:<occ>", c: navy)
  msg(xp, xw, 1.1, "found: receipt r-91", c: heal, dash: "dashed", mono: false)
  msg(xw, xs, 0.6, "report(Performed(Ref(receipt)))", c: heal)
  content((7.25, 0.35), ti("never: call the provider again without the key", size: 4.8pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Admission, time and supersession
// ═════════════════════════════════════════════════════════════

#let fig-supersede() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let txbar(x1, x2, y, body, st) = {
    let s = S(st)
    rect((x1, y - 0.2), (x2, y + 0.2), radius: 0.05, fill: s.fill, stroke: stk(st, w: 0.5pt))
    content(((x1 + x2) / 2, y), tm(body, size: 4.8pt, fill: s.text))
  }
  // Panel A
  content((0.0, 4.45), tb("A · No expectation before the model runs", size: 5.6pt, fill: crash), anchor: "west")
  line((0.0, 2.75), (11.0, 2.75), stroke: 0.4pt + slate.lighten(30%), mark: arrow-mark(slate))
  txbar(0.05, 2.35, 4.0, "receive m1 · queue job", "ok")
  rect((2.4, 3.85), (8.0, 4.15), radius: 0.15, fill: mist, stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  content((5.2, 4.0), ti("the model works on m1 …", size: 4.8pt))
  txbar(3.2, 7.3, 3.45, "receive m2 · happened: nothing waits", "ok")
  txbar(8.1, 10.9, 4.0, "recommend_once(m1) commits", "crash")
  content((9.5, 3.55), t("nothing supersedes it: a reply", size: 4.8pt, fill: crash))
  content((9.5, 3.33), t("to an old message is decided", size: 4.8pt, fill: crash))
  content((10.95, 2.9), t("time", size: 4.8pt, fill: slate), anchor: "east")
  // Panel B
  content((0.0, 2.25), tb("B · happened, then expect, under the subject lock", size: 5.6pt, fill: heal), anchor: "west")
  line((0.0, 0.5), (11.0, 0.5), stroke: 0.4pt + slate.lighten(30%), mark: arrow-mark(slate))
  txbar(0.05, 2.35, 1.8, "happened · expect(m1)", "ok")
  padlock((2.2, 1.43), c: navy)
  content((1.2, 1.42), t("m1 is pending", size: 4.8pt, fill: navy))
  rect((2.4, 1.65), (8.0, 1.95), radius: 0.15, fill: mist, stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  content((5.2, 1.8), ti("the model works on m1 …", size: 4.8pt))
  txbar(3.2, 7.3, 1.2, "happened · supersedes m1 · expect(m2)", "sup")
  padlock((7.15, 0.83), c: navy)
  txbar(8.1, 10.9, 1.8, "work(m1) settles", "heal")
  content((9.5, 1.35), t("Ended(Superseded): nothing written", size: 4.8pt, fill: heal))
  content((9.5, 1.13), t("m2's draft is the one decided", size: 4.8pt, fill: heal))
  content((10.95, 0.65), t("time", size: 4.8pt, fill: slate), anchor: "east")
  content((5.5, 0.15), ti("the subject lock (a load of an id that holds no entries) orders two admissions about one subject", size: 4.8pt), anchor: "center")
})


// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Four meanings of failure
// ═════════════════════════════════════════════════════════════


// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Bundles and what follows
// ═════════════════════════════════════════════════════════════

#let fig-bundle() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let txbar(x1, x2, y, body, st) = {
    let s = S(st)
    rect((x1, y - 0.2), (x2, y + 0.2), radius: 0.05, fill: s.fill, stroke: stk(st, w: 0.5pt))
    content(((x1 + x2) / 2, y), t(body, size: 4.8pt, fill: s.text))
  }
  content((0.0, 4.35), tb("A · An occurrence per command", size: 5.6pt, fill: crash), anchor: "west")
  txbar(0.2, 5.0, 3.85, "command 1: migrate · approved · released", "ok")
  txbar(0.9, 5.7, 3.3, "command 2: build · still awaiting a verdict", "ok")
  content((6.0, 3.85), t("the migration has run while the build", size: 4.8pt, fill: crash), anchor: "west")
  content((6.0, 3.62), t("can still be corrected or rejected", size: 4.8pt, fill: crash), anchor: "west")
  content((6.0, 3.3), tb("nothing says when the list is done", size: 5pt, fill: crash), anchor: "west")
  line((0.0, 2.75), (11.0, 2.75), stroke: (paint: mist.darken(15%), thickness: 0.4pt, dash: "dotted"))
  content((0.0, 2.4), tb("B · One occurrence whose output is the list", size: 5.6pt, fill: heal), anchor: "west")
  txbar(0.2, 3.0, 1.9, "recommended: migrate, build", "ok")
  txbar(3.6, 7.6, 1.9, "one verdict: build changed, with a reason", "sup")
  txbar(4.3, 8.3, 1.35, "the policy is asked again on the final list", "sup")
  arr((3.02, 1.9), (3.58, 1.9), c: slate)
  arr((5.95, 1.69), (5.95, 1.57), c: slate)
  arr((8.32, 1.35), (8.55, 1.55), c: heal)
  rect((8.6, 1.35), (11.0, 1.95), radius: 0.06, fill: heal-soft, stroke: 0.6pt + heal)
  content((9.8, 1.78), t("one release: the gated tool", size: 4.8pt, fill: heal.darken(20%)))
  content((9.8, 1.52), t("receives the final list", size: 4.8pt, fill: heal.darken(20%)))
  content((9.8, 1.15), t("once the policy's answer allows it", size: 4.8pt, fill: heal), anchor: "north")
  content((5.5, 0.55), ti("nothing runs while the list is judged; the record keeps the recommended list beside the released one", size: 4.8pt), anchor: "center")
})

#let fig-handover() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let xa = 1.0
  let xp = 3.7
  let xd = 6.6
  let xv = 9.9
  lane(xa, 5.0, 0.2, "Agent run 1", sub: "Fabric", state: "ok", w: 1.6)
  lane(xp, 5.0, 0.2, "Agent policy", sub: "before the tool body", state: "sup", w: 1.7)
  lane(xd, 5.0, 0.2, "Application", sub: "desk + follower", state: "ok", w: 1.7)
  lane(xv, 5.0, 0.2, "Validator", sub: "finance", state: "ok", w: 1.5)
  msg(xa, xp, 4.35, "call refund(80.00)")
  msg(xp, xa, 3.9, "HandOver(reason)", c: gold)
  cross((xa, 3.6), c: slate, size: 7pt)
  content((xa + 0.15, 3.55), t("run ends: HandedOver", size: 4.8pt, fill: slate), anchor: "west")
  msg(xa, xd, 3.15, "record the call: RunAction(run, action)")
  msg(xd, xv, 2.65, "card")
  msg(xv, xd, 2.25, "Correct 60.00 → released", c: heal)
  rect((xd - 0.85, 1.55), (xd + 0.85, 1.95), radius: 0.05, fill: gold-soft, stroke: 0.5pt + gold)
  content((xd, 1.75), t("settlement notice", size: 4.8pt, fill: ink))
  bx("run2", (2.35, 1.0), 2.9, 0.55, "Agent run 2: a fresh run", sub: "world as it is + the recorded outcome", state: "heal")
  arr((xd - 0.85, 1.6), (3.82, 1.08), c: heal)
  content((4.1, 0.6), t("its policy denies the gated call, so nothing is handed over twice", size: 4.8pt, fill: slate), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  Deployment: a typical architecture
// ═════════════════════════════════════════════════════════════

#let fig-deploy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // application
  rect((0.0, 0.0), (5.2, 4.4), radius: 0.12, fill: navy-soft.lighten(55%), stroke: 0.8pt + navy)
  content((0.15, 4.2), tb("The application", size: 5.6pt, fill: navy), anchor: "west")
  bx("in", (1.35, 2.4), 2.3, 0.6, "Trigger handler", sub: "happened · expect, one tx")
  bx("model", (3.95, 3.55), 2.0, 0.6, "Model worker", sub: "work", state: "sup")
  bx("ui", (1.35, 3.55), 2.3, 0.6, "Desk page / API", sub: "open card · decide")
  bx("fol", (3.95, 2.4), 2.0, 0.6, "Followers", sub: "tell · start next step")
  bx("tool", (2.6, 1.05), 4.6, 0.7, "Gated tools", sub: "guard · check · executor writes an instruction", state: "heal")
  // database
  rect((6.0, 1.4), (8.4, 4.4), radius: 0.12, fill: gold-soft.lighten(35%), stroke: 0.8pt + gold)
  content((7.2, 4.15), tb("Database", size: 5.6pt, fill: gold.darken(15%)))
  let rows = ("records (append-only)", "heads → queues", "pending wake-ups", "settlement notices", "instructions (outbox)")
  for (i, r) in rows.enumerate() {
    rect((6.15, 3.65 - i * 0.45), (8.25, 3.95 - i * 0.45), radius: 0.04, fill: paper, stroke: 0.4pt + gold)
    content((7.2, 3.8 - i * 0.45), t(r, size: 4.8pt, fill: ink))
  }
  arr((5.22, 3.0), (5.98, 3.0), c: navy)
  arr((5.98, 2.7), (5.22, 2.7), c: navy)
  lab((5.6, 3.08), "verbs", anchor: "south", fill: navy)
  // job queue
  bx("jobs", (9.95, 3.55), 2.0, 0.65, "Job queue", sub: "at-least-once delivery", state: "sup")
  arr((8.42, 3.55), (8.93, 3.55), c: gold)
  lab((9.95, 3.0), "delivers wake-ups to the desk", fill: gold.darken(15%))
  lab((9.95, 2.77), "and notices to followers", fill: gold.darken(15%))
  // provider
  bx("prov", (9.95, 1.25), 2.0, 0.65, "Provider", sub: "dedupes by release key", state: "dark")
  arr((8.42, 1.85), (8.93, 1.35), c: heal)
  lab((9.95, 0.8), "via an outbox worker", anchor: "north", fill: heal)
  // humans and models
  bx("val", (1.35, 5.2), 2.3, 0.55, "Validators", sub: "people holding decision sets", state: "ghost")
  bx("llm", (3.95, 5.2), 2.0, 0.55, "Model provider", sub: "or rules, agents", state: "ghost")
  line((1.35, 4.92), (1.35, 3.87), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"), mark: (start: "stealth", end: "stealth", fill: slate, scale: 0.5))
  line((3.95, 4.92), (3.95, 3.87), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"), mark: (start: "stealth", end: "stealth", fill: slate, scale: 0.5))
})
