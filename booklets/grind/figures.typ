// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// A rounded chip with a label, centred at pos.
#let chip(pos, w, body, state: "ok", h: 0.42, size: 5.2pt, name: none) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: h / 2,
    fill: s.fill, stroke: stk(state), name: name)
  content(pos, tb(body, size: size, fill: s.text))
}

// A numbered gold step marker.
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.8pt, fill: paper))
}

// A crash mark.
#let cross(pos, size: 8pt) = {
  import cetz.draw: *
  content(pos, tb("×", size: size, fill: crash))
}

#let dashed(c, w: 0.5pt) = (paint: c, thickness: w, dash: "dashed")
#let dotted(c, w: 0.5pt) = (paint: c, thickness: w, dash: "dotted")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  // a tall stack of table rows, some locked, receding upwards
  for i in range(26) {
    let y = 6 + i * 4.6
    let x0 = 22 + calc.rem(i * 7, 5) * 0.6
    let w = 108
    seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
    let kind = calc.rem(seed, 9)
    let (fill, st) = if kind == 0 { (gold.transparentize(55%), gold) }
      else if kind == 1 { (crash.transparentize(70%), crash.lighten(20%)) }
      else if kind < 4 { (heal.transparentize(78%), heal.lighten(30%)) }
      else { (rgb("#9fb6d4").transparentize(86%), rgb("#9fb6d4").transparentize(40%)) }
    rect((x0, y), (x0 + w, y + 3.2), radius: 1.2, fill: fill, stroke: 0.3pt + st)
    for k in range(4) {
      rect((x0 + 4 + k * 24, y + 1.1), (x0 + 4 + k * 24 + 14 - calc.rem(seed + k, 6), y + 2.1),
        radius: 0.5, fill: paper.transparentize(80%), stroke: none)
    }
    if kind == 0 {
      // a padlock on a claimed row
      arc((x0 + w - 6, y + 1.9), start: 0deg, stop: 180deg, radius: 0.8, anchor: "origin", stroke: 0.6pt + gold)
      rect((x0 + w - 7.1, y + 0.6), (x0 + w - 4.9, y + 2.0), radius: 0.2, fill: gold, stroke: none)
    }
  }
  // three consumers reaching in
  for (j, yy) in ((28,), (61,), (94,)).enumerate() {
    let y = yy.at(0)
    circle((10, y), radius: 3.2, fill: gold.transparentize(15%), stroke: none)
    for k in range(4) {
      circle((10, y), radius: 3.2 + (4 - k) * 1.0, fill: gold.transparentize(90%), stroke: none)
    }
    line((13.5, y), (21, y + 0.8), stroke: 0.6pt + gold.lighten(20%), mark: (end: "stealth", fill: gold, scale: 0.5))
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — Why jobs exist
// ═════════════════════════════════════════════════════════════

#let fig-inline-vs-job() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // Left: inline work in the request
  content((2.7, 3.55), tb("Inline · the request does the work", size: 6.2pt, fill: crash))
  chip((0.7, 2.9), 1.0, "request", state: "ok")
  line((1.25, 2.9), (1.75, 2.9), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  rect((1.8, 2.65), (4.9, 3.15), radius: 0.08, fill: crash-soft, stroke: 0.6pt + crash)
  content((3.35, 2.9), t("write order · call provider · send mail", size: 4.9pt, fill: crash))
  line((4.95, 2.9), (5.25, 2.9), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((5.3, 2.9), tb("200", size: 5pt), anchor: "west")
  // failure notes
  let notes = (
    "the caller waits for the slowest dependency",
    "a crash mid-way leaves no record of what remains",
    "a retry by the caller repeats what already ran",
  )
  for (i, n) in notes.enumerate() {
    let y = 2.25 - i * 0.32
    content((0.25, y), tb("×", size: 5.6pt, fill: crash), anchor: "west")
    content((0.5, y), t(n, size: 5pt, fill: ink), anchor: "west")
  }

  line((5.95, 0.4), (5.95, 3.7), stroke: dotted(mist.darken(15%)))

  // Right: admission + execution
  content((8.85, 3.55), tb("Admitted · a job does the work", size: 6.2pt, fill: heal))
  chip((6.75, 2.9), 1.0, "request", state: "ok")
  line((7.3, 2.9), (7.65, 2.9), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  rect((7.7, 2.65), (9.95, 3.15), radius: 0.08, fill: heal-soft, stroke: 0.6pt + heal)
  content((8.82, 2.9), t("write order + job row", size: 4.9pt, fill: heal))
  line((10.0, 2.9), (10.3, 2.9), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((10.35, 2.9), tb("202", size: 5pt), anchor: "west")
  // the table and worker
  rect((7.7, 1.55), (9.95, 2.2), radius: 0.08, fill: paper, stroke: 0.6pt + navy)
  content((8.82, 2.02), tm("grind_jobs", size: 4.8pt), anchor: "center")
  for k in range(3) {
    rect((7.85 + k * 0.7, 1.65), (8.4 + k * 0.7, 1.85), radius: 0.03, fill: if k == 0 { gold-soft } else { navy-soft }, stroke: none)
  }
  line((8.82, 2.62), (8.82, 2.24), stroke: 0.5pt + heal, mark: arrow-mark(heal))
  chip((8.82, 0.95), 1.5, "worker · later", state: "sup")
  line((8.82, 1.52), (8.82, 1.18), stroke: 0.5pt + gold, mark: arrow-mark(gold))
  content((9.7, 0.95), t("provider · mail", size: 4.9pt, fill: slate), anchor: "west")
  line((9.6, 0.95), (9.68, 0.95), stroke: 0.5pt + slate)
  content((8.82, 0.45), ti("the durable row outlives the request,", size: 5pt, fill: heal), anchor: "center")
  content((8.82, 0.2), ti("the node and the first attempt", size: 5pt, fill: heal), anchor: "center")
})

// The Grind job lifecycle, grouped
#let fig-lifecycle() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // groups
  rect((0.1, 1.15), (2.25, 3.95), radius: 0.15, fill: navy-soft.lighten(40%), stroke: dashed(navy.lighten(30%)))
  content((1.17, 3.75), tb("waiting", size: 5.4pt, fill: navy))
  rect((7.65, 0.0), (10.95, 3.95), radius: 0.15, fill: heal-soft.lighten(40%), stroke: dashed(heal.lighten(20%)))
  content((9.3, 3.75), tb("terminal · finished", size: 5.4pt, fill: heal))
  let w = 1.7
  chip((1.17, 3.25), w, "queued")
  chip((1.17, 2.5), w, "scheduled")
  chip((1.17, 1.75), w, "retryable")
  chip((4.85, 2.5), 1.6, "executing", state: "sup", name: "ex")
  let terms = ("succeeded", "business_failed", "runtime_failed", "contract_mismatch", "discarded", "cancelled")
  for (i, s) in terms.enumerate() {
    chip((9.3, 3.2 - i * 0.55), 2.55, s, state: "heal", h: 0.38, size: 5pt)
  }
  chip((4.85, 0.55), 1.6, "uncertain", state: "crash", name: "un")
  // claim
  line((2.3, 2.62), (4.0, 2.62), stroke: 0.7pt + navy, mark: arrow-mark(navy))
  content((3.15, 2.72), t("claim", size: 4.9pt, fill: navy), anchor: "south")
  // back to waiting
  line((4.0, 2.38), (2.3, 2.38), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((3.15, 2.28), t("retry · snooze · release", size: 4.6pt, fill: slate), anchor: "north")
  // ack to terminal
  line((5.7, 2.5), (7.6, 2.5), stroke: 0.7pt + heal, mark: arrow-mark(heal))
  content((6.65, 2.6), t("fenced ack", size: 4.9pt, fill: heal), anchor: "south")
  // to uncertain
  line((4.85, 2.25), (4.85, 0.8), stroke: 0.7pt + crash, mark: arrow-mark(crash))
  content((4.95, 1.72), t("abandoned attempt", size: 4.6pt, fill: crash), anchor: "west")
  content((4.95, 1.48), t("or Uncertain response", size: 4.6pt, fill: crash), anchor: "west")
  // resolution
  line((5.7, 0.55), (7.6, 0.55), stroke: 0.7pt + gold, mark: arrow-mark(gold))
  content((6.65, 0.65), t("confirm success", size: 4.6pt, fill: gold.darken(10%)), anchor: "south")
  content((6.65, 0.45), t("or failure", size: 4.6pt, fill: gold.darken(10%)), anchor: "north")
  // authorized replay back to waiting
  bezier((4.05, 0.5), (1.17, 1.1), (2.6, 0.2), (1.2, 0.5), stroke: 0.7pt + gold, mark: arrow-mark(gold))
  content((2.0, 0.28), t("authorised replay", size: 4.6pt, fill: gold.darken(10%)), anchor: "north")
  // cancel from waiting
  bezier((0.3, 1.1), (7.6, -0.2), (0.2, -0.45), (6.0, -0.45), stroke: dashed(slate, w: 0.55pt), mark: arrow-mark(slate))
  content((4.85, -0.4), t("cancel before run", size: 4.6pt, fill: slate), anchor: "north")
  // nonterminal note
  content((4.85, 0.18), ti("nonterminal · never pruned", size: 4.6pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — PostgreSQL as a queue
// ═════════════════════════════════════════════════════════════

#let fig-skip-locked() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let rows = 8
  let x0 = 3.6
  let rw = 4.6
  let rh = 0.34
  let top = 3.6
  content((x0 + rw / 2, top + 0.35), tb("due rows · ORDER BY available_at, id", size: 5.4pt, fill: navy))
  // owners: which consumer holds row i (none = -1)
  let owner = (0, 0, 1, 1, 2, 2, -1, -1)
  let colors = (navy, heal, gold)
  for i in range(rows) {
    let y = top - i * (rh + 0.08)
    let o = owner.at(i)
    let fill = if o == -1 { paper } else { colors.at(o).transparentize(82%) }
    rect((x0, y - rh), (x0 + rw, y), radius: 0.05, fill: fill, stroke: 0.5pt + mist.darken(25%))
    content((x0 + 0.12, y - rh / 2), tm("job " + str(4801 + i), size: 4.8pt, fill: ink), anchor: "west")
    if o != -1 {
      padlock((x0 + rw - 0.3, y - rh / 2 - 0.02), c: colors.at(o))
    } else {
      content((x0 + rw - 0.12, y - rh / 2), t("free", size: 4.8pt, fill: slate), anchor: "east")
    }
  }
  // consumers
  let names = ("consumer A", "consumer B", "consumer C")
  for (j, n) in names.enumerate() {
    let y = top - 0.35 - j * 1.15
    chip((1.0, y), 1.6, n, state: if j == 0 { "ok" } else if j == 1 { "heal" } else { "sup" })
    // arrows to the two rows they hold
    for k in (2 * j, 2 * j + 1) {
      let ry = top - k * (rh + 0.08) - rh / 2
      line((1.85, y), (x0 - 0.05, ry), stroke: 0.55pt + colors.at(j), mark: arrow-mark(colors.at(j)))
    }
  }
  // consumer C's scan skipping locked rows
  let yc = top - 0.35 - 2 * 1.15
  content((x0 + rw + 0.25, top - 0.2), t("each claim:", size: 5pt, fill: slate), anchor: "west")
  content((x0 + rw + 0.25, top - 0.45), tm("FOR NO KEY UPDATE", size: 4.8pt), anchor: "west")
  content((x0 + rw + 0.25, top - 0.68), tm("SKIP LOCKED LIMIT n", size: 4.8pt), anchor: "west")
  content((x0 + rw + 0.25, top - 1.15), ti("a locked row is passed over,", size: 4.9pt), anchor: "west")
  content((x0 + rw + 0.25, top - 1.38), ti("not waited for", size: 4.9pt), anchor: "west")
  content((x0 + rw + 0.25, top - 2.1), ti("concurrent claims take", size: 4.9pt), anchor: "west")
  content((x0 + rw + 0.25, top - 2.33), ti("disjoint rows", size: 4.9pt), anchor: "west")
  content((x0 + rw + 0.25, top - 3.0), ti("the next claim starts", size: 4.9pt), anchor: "west")
  content((x0 + rw + 0.25, top - 3.23), ti("at job 4807", size: 4.9pt), anchor: "west")
  line((x0 + rw + 0.2, top - 3.1), (x0 + rw + 0.02, top - 6 * (rh + 0.08) - rh / 2), stroke: 0.5pt + slate, mark: arrow-mark(slate))
})

#let fig-mvcc() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let versions = (
    ("v1", "INSERT", "queued"),
    ("v2", "claim", "executing"),
    ("v3", "renew", "executing"),
    ("v4", "renew", "executing"),
    ("v5", "ack", "succeeded"),
  )
  content((0, 3.3), tb("One job, one logical row, five physical versions", size: 6pt, fill: navy), anchor: "west")
  for (i, (v, op, st)) in versions.enumerate() {
    let x = 0.15 + i * 2.25
    let live = i == 4
    rect((x, 1.9), (x + 1.85, 2.75), radius: 0.08,
      fill: if live { heal-soft } else { mist.lighten(10%) },
      stroke: if live { 0.7pt + heal } else { dashed(slate) })
    content((x + 0.12, 2.58), tm(v, size: 5pt, fill: if live { heal } else { slate }), anchor: "west")
    content((x + 1.73, 2.58), t(op, size: 4.8pt, fill: slate), anchor: "east")
    content((x + 0.925, 2.15), tb(st, size: 5pt, fill: if live { heal } else { slate }))
    if not live {
      content((x + 0.925, 1.72), t("dead once no snapshot", size: 4.6pt, fill: slate), anchor: "north")
      content((x + 0.925, 1.5), t("can still see it", size: 4.6pt, fill: slate), anchor: "north")
    } else {
      content((x + 0.925, 1.72), t("the live version", size: 4.6pt, fill: heal), anchor: "north")
    }
    if i < 4 {
      line((x + 1.88, 2.32), (x + 2.22, 2.32), stroke: 0.5pt + slate, mark: arrow-mark(slate))
    }
  }
  // long transaction horizon
  rect((0.15, 0.55), (11.15, 0.85), radius: 0.15, fill: crash.transparentize(85%), stroke: 0.6pt + crash)
  content((0.3, 0.7), t("a long transaction elsewhere holds an old snapshot", size: 5pt, fill: crash), anchor: "west")
  content((11.0, 0.7), t("xmin horizon", size: 5pt, fill: crash), anchor: "east")
  content((5.65, 0.35), ti("while it stays open VACUUM must keep v1–v4, and every claim's index scan steps over them", size: 5pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Admission
// ═════════════════════════════════════════════════════════════

#let fig-outbox() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the transaction
  rect((0.2, 0.4), (5.8, 3.3), radius: 0.15, fill: gold-soft.lighten(45%), stroke: 0.7pt + gold)
  content((3.0, 3.1), tm("pog.transaction(db, fn(tx) { … })", size: 5pt, fill: gold.darken(15%)))
  let stmt(y, body, sub) = {
    rect((0.45, y - 0.25), (5.55, y + 0.25), radius: 0.06, fill: paper, stroke: 0.5pt + navy)
    content((0.6, y + 0.05), tm(body, size: 4.8pt), anchor: "west")
    content((5.42, y), ti(sub, size: 4.6pt), anchor: "east")
  }
  stmt(2.55, "INSERT INTO orders …", "application")
  stmt(1.85, "grind.submit_in(jobs, tx, job)", "job row")
  stmt(1.3, "  ↳ INSERT grind_jobs, receipt", "same tx")
  content((3.0, 0.68), ti("Grind sends no BEGIN or COMMIT", size: 4.8pt, fill: gold.darken(15%)))
  // outcomes
  line((5.85, 2.3), (7.0, 2.85), stroke: 0.7pt + heal, mark: arrow-mark(heal))
  line((5.85, 1.4), (7.0, 0.85), stroke: 0.7pt + crash, mark: arrow-mark(crash))
  rect((7.05, 2.5), (11.1, 3.25), radius: 0.08, fill: heal-soft, stroke: 0.6pt + heal)
  content((9.07, 3.03), tb("COMMIT", size: 5.4pt, fill: heal))
  content((9.07, 2.72), t("order and job are both durable", size: 4.8pt, fill: ink))
  rect((7.05, 0.45), (11.1, 1.2), radius: 0.08, fill: crash-soft.lighten(30%), stroke: 0.6pt + crash)
  content((9.07, 0.98), tb("ROLLBACK", size: 5.4pt, fill: crash))
  content((9.07, 0.67), t("neither exists; nothing to undo", size: 4.8pt, fill: ink))
  content((9.07, 1.85), ti("the reply is staged admission,", size: 4.8pt), anchor: "center")
  content((9.07, 1.6), ti("not proof of commit", size: 4.8pt), anchor: "center")
})

#let fig-reconcile() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lanes = ((1.0, "Application"), (5.0, "Grind"), (9.4, "PostgreSQL"))
  for (x, n) in lanes {
    rect((x - 0.9, 4.25), (x + 0.9, 4.7), radius: 0.08, fill: navy-soft, stroke: 0.6pt + navy)
    content((x, 4.475), tb(n, fill: navy))
    line((x, 4.25), (x, -0.15), stroke: dashed(slate))
  }
  let msg(y, a, b, body, c: navy, dash: false) = {
    line((a, y), (b, y), stroke: if dash { dashed(c, w: 0.7pt) } else { 0.7pt + c }, mark: arrow-mark(c))
    content(((a + b) / 2, y + 0.06), tm(body, size: 4.7pt, fill: c), anchor: "south")
  }
  msg(3.85, 1.05, 4.95, "submit(jobs, job) · key order-77")
  msg(3.35, 5.05, 9.35, "INSERT job + receipt(order-77, sha256)")
  msg(2.85, 5.05, 9.35, "COMMIT")
  rect((9.32, 2.65), (9.48, 2.95), fill: heal, stroke: none)
  content((9.55, 2.8), t("committed", size: 4.6pt, fill: heal), anchor: "west")
  // lost reply
  line((9.35, 2.45), (6.2, 2.45), stroke: dashed(crash, w: 0.7pt))
  cross((6.0, 2.45))
  content((7.8, 2.38), t("reply lost", size: 4.7pt, fill: crash), anchor: "north")
  msg(1.95, 4.95, 1.05, "CommitUnknown(pending)", c: crash)
  content((1.1, 1.82), ti("keep pending; do not", size: 4.6pt), anchor: "north-west")
  content((1.1, 1.6), ti("build a fresh job", size: 4.6pt), anchor: "north-west")
  msg(1.1, 1.05, 4.95, "reconcile_submission(jobs, pending)", c: gold.darken(10%))
  msg(0.6, 5.05, 9.35, "SELECT receipt WHERE key = order-77", c: gold.darken(10%))
  msg(0.1, 4.95, 1.05, "Ok(Inserted(handle))", c: heal)
  content((5.1, -0.25), ti("no receipt yet: still CommitUnknown, not proof that nothing committed", size: 4.6pt), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Delivery guarantees
// ═════════════════════════════════════════════════════════════

#let fig-delivery() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let row(y, title, sub, items, crash-at, result, c) = {
    content((0, y + 0.18), tb(title, size: 5.6pt, fill: c), anchor: "west")
    content((0, y - 0.1), ti(sub, size: 4.7pt), anchor: "west")
    for (i, (label, st)) in items.enumerate() {
      let x = 3.1 + i * 1.75
      chip((x, y), 1.5, label, state: st, size: 4.9pt)
      if i < items.len() - 1 { line((x + 0.77, y), (x + 0.98, y), stroke: 0.5pt + slate, mark: arrow-mark(slate)) }
    }
    let xc = 3.1 + crash-at * 1.75 + 0.875
    cross((xc, y + 0.36), size: 7.5pt)
    content((9.0, y + 0.1), t(result, size: 4.8pt, fill: c), anchor: "west")
  }
  row(2.6, "At most once", "acknowledge first", (("take", "ok"), ("ack", "ok"), ("effect", "off")), 1, "crash: effect lost", crash)
  row(1.55, "At least once", "acknowledge last", (("take", "ok"), ("effect", "heal"), ("ack", "off")), 1, "crash: effect repeated", gold.darken(10%))
  row(0.5, "Effectively once", "dedupe at the effect", (("take", "ok"), ("effect + key", "heal"), ("ack", "off")), 1, "repeat absorbed by key", heal)
  content((5.75, -0.15), ti("the crash lands between the same two steps in every row; only the order and the receiver change", size: 4.8pt), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Leases and fences
// ═════════════════════════════════════════════════════════════

#let fig-fence() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // token card
  rect((0.1, 0.3), (4.9, 3.5), radius: 0.15, fill: codebg, stroke: 0.8pt + gold)
  content((2.5, 3.25), tb("Attempt fence", size: 6pt, fill: gold.darken(15%)))
  let fields = (
    ("job", "4812", "the row"),
    ("attempt id", "90311", "new on every claim"),
    ("epoch", "7", "increments on every claim"),
    ("owner", "node · incarnation", "who claimed it"),
    ("lease expiry", "db clock + 30 s", "renewed every 10 s"),
  )
  for (i, (k, v, why)) in fields.enumerate() {
    let y = 2.8 - i * 0.5
    rect((0.3, y - 0.2), (4.7, y + 0.2), radius: 0.04, fill: if calc.even(i) { paper } else { mist.lighten(40%) }, stroke: none)
    content((0.42, y), tm(k, size: 4.9pt), anchor: "west")
    content((2.35, y + 0.05), tb(v, size: 4.9pt, fill: ink), anchor: "west")
    content((2.35, y - 0.12), t(why, size: 4.3pt, fill: slate), anchor: "west")
  }
  // write predicate
  line((4.95, 1.9), (5.55, 1.9), stroke: 0.7pt + gold, mark: arrow-mark(gold))
  rect((5.6, 0.75), (11.1, 3.05), radius: 0.1, fill: paper, stroke: 0.6pt + navy)
  content((5.75, 2.85), tb("every write Grind makes for the attempt", size: 5.4pt, fill: navy), anchor: "north-west")
  let pred = (
    ("1", "the job is still executing"),
    ("2", "its attempt id and epoch are these"),
    ("3", "its owner is this runtime incarnation"),
    ("4", "the lease is live on the database clock"),
  )
  for (i, (n, p)) in pred.enumerate() {
    let y = 2.35 - i * 0.38
    step(int(n), (5.95, y))
    content((6.18, y), t(p, size: 5pt, fill: ink), anchor: "west")
  }
  content((8.35, 0.95), ti("checked inside the same UPDATE that writes", size: 4.8pt, fill: navy), anchor: "center")
  content((8.35, 0.5), ti("zero rows updated = no authority, whatever the process believes", size: 4.8pt, fill: crash), anchor: "north")
  content((2.5, 0.12), ti("the retry ordinal is not in the fence", size: 4.8pt), anchor: "north")
})

#let fig-stale-writer() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 1.6
  let lanes = ((3.2, "Node A"), (1.9, "PostgreSQL"), (0.6, "Node B"))
  for (y, n) in lanes {
    content((x0 - 0.15, y), tb(n, size: 5.4pt), anchor: "east")
    line((x0, y), (11.2, y), stroke: 0.5pt + mist.darken(15%))
  }
  // claim by A
  line((2.0, 3.1), (2.0, 2.0), stroke: 0.6pt + navy, mark: arrow-mark(navy))
  content((2.05, 2.65), tm("claim · epoch 7", size: 4.6pt), anchor: "west")
  // A running then paused
  rect((2.0, 3.12), (3.4, 3.28), fill: navy.lighten(20%), stroke: none)
  rect((3.4, 3.08), (8.0, 3.32), fill: crash.transparentize(80%), stroke: dashed(crash))
  content((5.7, 3.42), t("paused: GC, partition, suspended VM", size: 4.7pt, fill: crash), anchor: "south")
  // lease bar in DB
  rect((2.0, 1.84), (5.4, 1.96), fill: heal.transparentize(40%), stroke: none)
  content((3.7, 1.75), t("lease (renewals stop)", size: 4.5pt, fill: heal), anchor: "north")
  line((5.4, 1.6), (5.4, 2.2), stroke: dashed(crash))
  content((5.4, 2.25), t("expires", size: 4.6pt, fill: crash), anchor: "south")
  // recovery
  line((6.0, 1.85), (6.0, 0.7), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((6.05, 1.3), tm("replay · epoch 8", size: 4.6pt, fill: heal), anchor: "west")
  rect((6.0, 0.52), (9.2, 0.68), fill: heal.lighten(10%), stroke: none)
  content((7.6, 0.4), t("B runs the attempt it now owns", size: 4.6pt, fill: heal), anchor: "north")
  // A wakes and acks
  line((8.3, 3.1), (8.3, 2.0), stroke: 0.7pt + crash, mark: arrow-mark(crash))
  content((8.35, 2.65), tm("ack · epoch 7", size: 4.6pt, fill: crash), anchor: "west")
  rect((8.05, 1.68), (10.9, 2.12), radius: 0.06, fill: crash-soft, stroke: 0.6pt + crash)
  content((9.47, 1.9), tb("0 rows · stale fence refused", size: 4.8pt, fill: crash))
  content((1.9, 0.0), ti("under the default HoldUncertain, recovery holds the job uncertain instead of replaying; the refusal is the same", size: 4.7pt), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Acknowledgement
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Retries
// ═════════════════════════════════════════════════════════════

#let chart-backoff() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let log(v) = calc.log(v, base: 10)
  let x0 = 1.3
  let y0 = 0.4
  let sx = 0.48
  let lo = 0.0
  let hi = 6.0
  let h = 3.2
  let Y(v) = y0 + (log(v) - lo) / (hi - lo) * h
  let X(n) = x0 + (n - 1) * sx
  // grid
  for (e, l) in ((0, "1 s"), (1, "10 s"), (2, "100 s"), (3, "17 min"), (4, "2.8 h"), (5, "28 h"), (6, "11.6 d")) {
    let y = y0 + (e - lo) / (hi - lo) * h
    line((x0, y), (X(20) + 0.1, y), stroke: (paint: if e == 0 { slate } else { mist }, thickness: 0.4pt))
    content((x0 - 0.1, y), t(l, size: 4.6pt, fill: slate), anchor: "east")
  }
  for n in range(1, 21) {
    if calc.rem(n, 2) == 1 or n == 20 {
      content((X(n), y0 - 0.1), t(str(n), size: 4.6pt, fill: slate), anchor: "north")
    }
  }
  content((X(10.5), y0 - 0.4), t("failed attempt", size: 4.8pt, fill: slate), anchor: "north")
  content((x0 - 1.05, y0 + h / 2), t("delay before next try", size: 4.8pt, fill: slate), angle: 90deg)
  // day line
  line((x0, Y(86400)), (X(20) + 0.1, Y(86400)), stroke: dashed(gold))
  content((x0 + 0.05, Y(86400) + 0.04), t("1 day", size: 4.6pt, fill: gold.darken(10%)), anchor: "south-west")
  // series
  let grind(n) = calc.min(15 * calc.pow(2, n - 1), 86400)
  let river(n) = calc.pow(n, 4)
  let sidekiq(n) = calc.pow(n - 1, 4) + 15
  // grind jitter band
  let band = range(1, 21).map(n => (X(n), Y(grind(n) * 1.1)))
  let base = range(1, 21).rev().map(n => (X(n), Y(grind(n))))
  line(..band, ..base, close: true, fill: heal.transparentize(80%), stroke: none)
  for (f, c, name) in ((grind, heal, "Grind"), (sidekiq, crash, "Sidekiq"), (river, navy, "River")) {
    let pts = range(1, 21).map(n => (X(n), Y(f(n))))
    line(..pts, stroke: 0.9pt + c)
    for p in pts { circle(p, radius: 0.045, fill: c, stroke: none) }
  }
  content((X(20) + 0.12, Y(river(20)) + 0.12), tb("River · n⁴ s", size: 4.8pt, fill: navy), anchor: "west")
  content((X(20) + 0.12, Y(sidekiq(20)) - 0.22), tb("Sidekiq · r⁴ + 15 s", size: 4.8pt, fill: crash), anchor: "west")
  content((X(9), Y(86400) + 0.08), tb("Grind · 15 s × 2ⁿ⁻¹, capped at one day", size: 4.8pt, fill: heal), anchor: "south")
  content((X(3), Y(grind(3)) + 0.25), t("+ up to 10 % jitter", size: 4.6pt, fill: heal), anchor: "south-east")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Uncertain effects
// ═════════════════════════════════════════════════════════════

#let fig-crash-paths() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let flow(y, title, sub, items, c) = {
    content((0, y + 0.55), tb(title, size: 5.8pt, fill: c), anchor: "west")
    content((0, y + 0.3), ti(sub, size: 4.7pt), anchor: "west")
    let x = 0.0
    for (i, (w, label, st, gap)) in items.enumerate() {
      chip((x + w / 2, y - 0.15), w, label, state: st, size: 4.8pt)
      if i < items.len() - 1 {
        line((x + w + 0.03, y - 0.15), (x + w + 0.37, y - 0.15), stroke: 0.5pt + slate, mark: arrow-mark(slate))
      }
      if gap != none {
        content((x + w + 0.2, y - 0.4), t(gap, size: 4.3pt, fill: slate), anchor: "north")
      }
      x = x + w + 0.4
    }
  }
  flow(2.35, "Oban Basic · rescue by age", "Lifeline moves old executing rows back to available",
    ((1.4, "effect sent", "heal", none), (1.2, "node dies", "crash", "1 h"), (1.7, "rescued: available", "ok", none), (1.3, "effect again", "crash", none), (1.5, "completed", "ok", none)), navy)
  flow(0.65, "Grind · HoldUncertain", "lease expiry, timeout or crash holds the job for a decision",
    ((1.4, "effect sent", "heal", none), (1.2, "node dies", "crash", "1 lease"), (1.6, "uncertain + mark", "crash", none), (2.0, "settlement or operator", "sup", none), (2.1, "confirm · or replay", "heal", none)), heal)
  content((0, -0.25), ti("Oban waits one hour by default before rescue; Grind recovers once the lease (30 s by default) has expired; only Grind asks before running the handler again", size: 4.6pt), anchor: "north-west")
})

#let fig-settlement-tx() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  rect((0.1, 0.25), (7.0, 4.0), radius: 0.15, fill: gold-soft.lighten(45%), stroke: 0.7pt + gold)
  content((3.55, 3.78), tb("One Grind-owned transaction per settlement try", size: 5.6pt, fill: gold.darken(15%)))
  let stmt(y, n, body, who, c) = {
    rect((0.35, y - 0.24), (6.75, y + 0.24), radius: 0.06, fill: paper, stroke: 0.5pt + c)
    step(n, (0.6, y))
    content((0.85, y), t(body, size: 4.9pt, fill: ink), anchor: "west")
    content((6.62, y), ti(who, size: 4.5pt, fill: c), anchor: "east")
  }
  stmt(3.3, 1, "lock the job; check it is still uncertain and due", "Grind", navy)
  stmt(2.75, 2, "decode its stored input with the worker's codec", "Grind", navy)
  stmt(2.2, 3, "your function: short writes to your own tables", "application", heal)
  stmt(1.65, 4, "optional follow-up job, admitted in the same transaction", "application", heal)
  stmt(1.1, 5, "attributed decision record, one per abandoned attempt", "Grind", navy)
  stmt(0.55, 6, "apply the decision to the job", "Grind", navy)
  // outcomes
  line((7.05, 2.6), (7.75, 3.0), stroke: 0.7pt + heal, mark: arrow-mark(heal))
  line((7.05, 1.4), (7.75, 1.0), stroke: 0.7pt + crash, mark: arrow-mark(crash))
  rect((7.8, 2.55), (11.15, 3.6), radius: 0.08, fill: heal-soft, stroke: 0.6pt + heal)
  content((9.47, 3.35), tb("COMMIT", size: 5.4pt, fill: heal))
  content((9.47, 3.05), t("all six effects together;", size: 4.7pt))
  content((9.47, 2.8), t("follow-up runs afterwards", size: 4.7pt))
  rect((7.8, -0.05), (11.15, 1.5), radius: 0.08, fill: crash-soft.lighten(30%), stroke: 0.6pt + crash)
  content((9.47, 1.25), tb("any failure", size: 5.4pt, fill: crash))
  content((9.47, 0.95), t("nothing commits; job stays", size: 4.7pt))
  content((9.47, 0.7), t("uncertain, due at its take time", size: 4.7pt))
  content((9.47, 0.4), ti("replay under a pending cancel:", size: 4.5pt))
  content((9.47, 0.15), ti("declined, left for an operator", size: 4.5pt))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Cancellation
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Scheduling
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 11 — Retention
// ═════════════════════════════════════════════════════════════

#let fig-retention() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 2.9
  let xa = x0
  let xf = x0 + 1.9
  let xp = x0 + 6.6
  let xe = 11.1
  // phases
  content((xa, 3.6), t("admitted", size: 4.8pt, fill: navy), anchor: "south")
  content((xf, 3.6), t("finished_at", size: 4.8pt, fill: heal), anchor: "south")
  content((xp, 3.6), t("pruned", size: 4.8pt, fill: crash), anchor: "south")
  for (x, c) in ((xa, navy), (xf, heal), (xp, crash)) {
    line((x, 3.55), (x, 0.2), stroke: dashed(c))
  }
  line((xf, 4.0), (xp, 4.0), stroke: 0.5pt + gold, mark: (start: "stealth", end: "stealth", fill: gold, scale: 0.35))
  content(((xf + xp) / 2, 4.05), t("retention · 7 days default, at the next pruner tick after", size: 4.5pt, fill: gold.darken(10%)), anchor: "south")
  let bar(y, label, a, b, c, note: none) = {
    content((x0 - 0.15, y), t(label, size: 4.9pt, fill: ink), anchor: "east")
    rect((a, y - 0.12), (b, y + 0.12), radius: 0.12, fill: c.transparentize(55%), stroke: none)
    if note != none { content((b + 0.1, y), t(note, size: 4.5pt, fill: c), anchor: "west") }
  }
  bar(3.1, "job row and outcome", xa, xp, navy)
  bar(2.6, "admission receipt", xa, xp, navy, note: "reconcile ends")
  bar(2.1, "acknowledgement receipt", xa + 0.9, xp, navy)
  bar(1.6, "retained uniqueness key", xa, xp, navy, note: "key reopens")
  bar(1.1, "uncertain job", xa + 0.9, xe, crash, note: none)
  content((xe - 0.08, 1.1), t("never pruned", size: 4.4pt, fill: paper), anchor: "east")
  bar(0.55, "your business ledger", xa, xe, heal)
  content((xe - 0.08, 0.55), t("your retention", size: 4.4pt, fill: paper), anchor: "east")
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
