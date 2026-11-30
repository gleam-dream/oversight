// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local primitives ─────────────────────────────────────────

// A rounded box centred at pos, filled by state
#let bx(pos, w, h, body, state: "ok", name: none, r: 0.07) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: r,
    fill: s.fill, stroke: stk(state), name: name)
  content(pos, align(center, body))
}

// An arrow in one colour
#let arr(a, b, c: slate, w: 0.6pt, dash: none) = cetz.draw.line(a, b,
  stroke: (paint: c, thickness: w, dash: dash), mark: arrow-mark(c))

// A numbered step marker
#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

// A table-like grid cell (left/bottom corner, size)
#let cell(x, y, w, h, body, fill: paper, stroke: 0.4pt + mist.darken(15%)) = {
  import cetz.draw: *
  rect((x, y), (x + w, y + h), fill: fill, stroke: stroke)
  content((x + w / 2, y + h / 2), body)
}

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  // a faint grid of key/value pairs, as a document seen from afar
  let seed = 11
  for row in range(26) {
    let x = 14.0
    for k in range(7) {
      seed = calc.rem(seed * 1103515245 + 12345, 2147483648)
      let len = 4 + calc.rem(seed, 12)
      if x + len < 140 {
        rect((x, 118 - row * 4.4), (x + len, 118.9 - row * 4.4), radius: 0.4,
          fill: rgb("#9fb6d4").transparentize(80% + calc.rem(k, 3) * 5%), stroke: none)
      }
      x += len + 3
    }
  }
  // the codec: one centre, three readings
  let c = (76, 66)
  for k in range(4) {
    circle(c, radius: 9 + (4 - k) * 1.3, fill: gold.transparentize(88% + k * 2%), stroke: none)
  }
  circle(c, radius: 9, fill: gold, stroke: none)
  let ends = ((32, 96), (120, 96), (76, 20))
  let cols = (rgb("#9fb6d4"), heal.lighten(30%), gold-soft)
  for (i, e) in ends.enumerate() {
    line(c, e, stroke: 0.8pt + cols.at(i).transparentize(20%))
    circle(e, radius: 4.2, fill: cols.at(i).transparentize(10%), stroke: none)
  }
  circle(c, radius: 20, stroke: (paint: gold.transparentize(55%), thickness: 0.4pt, dash: "dotted"))
})

// Small mark for the title page: one codec, three readings
#let mini-codec() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((2.0, 0.9), 1.5, 0.42, tb("Codec(a)", size: 5.6pt), state: "sup")
  bx((0.35, 0.2), 0.9, 0.32, t("native a", size: 4.8pt, fill: navy))
  bx((3.65, 0.2), 0.9, 0.32, t("JSON", size: 4.8pt, fill: navy))
  bx((2.0, -0.45), 0.9, 0.32, t("schema", size: 4.8pt, fill: heal), state: "heal")
  line((1.25, 0.8), (0.6, 0.38), stroke: 0.5pt + slate)
  line((2.75, 0.8), (3.4, 0.38), stroke: 0.5pt + slate)
  line((2.0, 0.69), (2.0, -0.29), stroke: 0.5pt + slate)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — The boundary
// ═════════════════════════════════════════════════════════════

#let fig-shotgun() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // left: shotgun parsing
  content((2.6, 4.75), tb("Checks spread through the code", size: 6.2pt, fill: crash))
  bx((2.6, 4.2), 2.6, 0.38, t("untrusted JSON text", fill: ink), state: "ghost")
  let steps = ("load the order", "apply the discount", "reserve stock", "charge the card")
  for (i, s) in steps.enumerate() {
    let y = 3.35 - i * 0.78
    bx((2.0, y), 2.3, 0.42, t(s, fill: navy), state: if i < 2 { "ok" } else if i == 2 { "ok" } else { "crash" })
    // a scattered check
    rect((3.35, y - 0.15), (4.95, y + 0.15), radius: 0.05, fill: crash-soft, stroke: 0.4pt + crash.lighten(30%))
    content((4.15, y), tm(("if no id …", "if qty < 0 …", "if sku = nil …", "if total ≠ …").at(i), size: 4.7pt, fill: crash))
    if i < 3 { arr((2.0, y - 0.22), (2.0, y - 0.56), c: slate) }
  }
  arr((2.0, 4.0), (2.0, 3.58), c: slate)
  content((2.0, 0.6), tb("×", size: 8pt, fill: crash))
  content((2.6, 0.25), ti("the fourth check fails after stock was reserved", fill: crash))

  line((5.6, 0.1), (5.6, 4.9), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))

  // right: parse at the boundary
  content((8.6, 4.75), tb("One parse at the boundary", size: 6.2pt, fill: heal))
  bx((8.6, 4.2), 2.6, 0.38, t("untrusted JSON text", fill: ink), state: "ghost")
  bx((8.6, 3.35), 2.6, 0.46, tb("decode with Codec(Order)", fill: ink), state: "sup")
  arr((8.6, 4.0), (8.6, 3.59), c: slate)
  // refusal branch
  arr((9.92, 3.35), (10.55, 3.35), c: crash)
  content((10.6, 3.48), t("refused", size: 4.9pt, fill: crash), anchor: "west")
  content((10.6, 3.22), tm("path + reason", size: 4.6pt, fill: crash), anchor: "west")
  arr((8.6, 3.11), (8.6, 2.75), c: heal)
  content((8.75, 2.93), t("Order, typed", size: 4.9pt, fill: heal), anchor: "west")
  let clean = ("apply the discount", "reserve stock", "charge the card")
  for (i, s) in clean.enumerate() {
    let y = 2.5 - i * 0.72
    bx((8.6, y), 2.3, 0.42, t(s, fill: navy))
    if i < 2 { arr((8.6, y - 0.22), (8.6, y - 0.5), c: slate) }
  }
  content((8.6, 0.25), ti("nothing runs until the whole input is known good", fill: heal))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — One definition, three readings
// ═════════════════════════════════════════════════════════════

#let fig-readings() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((5.75, 1.7), 2.4, 0.7, [#tb("Codec(User)", size: 6.6pt) \ #tm("one definition", size: 4.8pt, fill: slate)], state: "sup")
  bx((1.15, 1.7), 2.0, 0.62, [#tb("User", fill: navy) \ #t("native record", size: 4.8pt, fill: navy)])
  bx((10.35, 1.7), 2.1, 0.62, [#tb("JSON", fill: navy) \ #t("Value or text", size: 4.8pt, fill: navy)])
  // encode path above, decode path below
  arr((2.2, 1.92), (4.5, 1.92), c: navy)
  arr((7.0, 1.92), (9.25, 1.92), c: navy)
  content((3.35, 2.08), tm("encode", fill: navy), anchor: "south")
  content((8.1, 2.08), tm("encode", fill: navy), anchor: "south")
  arr((9.25, 1.48), (7.0, 1.48), c: heal)
  arr((4.5, 1.48), (2.2, 1.48), c: heal)
  content((8.1, 1.32), tm("decode", fill: heal), anchor: "north")
  content((3.35, 1.32), tm("decode", fill: heal), anchor: "north")
  // schema
  arr((5.75, 1.33), (5.75, 0.55), c: gold)
  bx((5.75, 0.25), 3.6, 0.52, [#tb("Schema") #h(3pt) #t("→ Draft 2020-12 document", size: 5pt, fill: slate)], state: "heal")
  content((5.9, 0.95), tm("schema", fill: gold), anchor: "west")
  // placeholder
  bx((5.75, 3.05), 2.9, 0.42, t("placeholder: any value of User", size: 5pt, fill: slate), state: "ghost")
  line((5.75, 2.82), (5.75, 2.07), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  content((5.9, 2.5), ti("used to describe, never sent"), anchor: "west")
})

#let fig-field() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // header: the call
  rect((0, 4.1), (11.4, 4.6), radius: 0.06, fill: codebg, stroke: none)
  line((0, 4.1), (0, 4.6), stroke: 1.6pt + gold)
  content((0.2, 4.35), tm("use age <- codec.field(\"age\", codec.integer_between(0, 150), get: fn(u) { u.age })", size: 5.2pt, fill: ink), anchor: "west")
  // encode lane
  content((0, 3.65), tb("Encode", size: 6.2pt, fill: navy), anchor: "west")
  let ey = 3.15
  bx((1.15, ey), 1.9, 0.48, t("User(…, age: 36)", fill: navy))
  arr((2.12, ey), (2.85, ey), c: navy)
  content((2.48, ey + 0.13), tm("get", size: 4.6pt), anchor: "south")
  bx((3.45, ey), 1.1, 0.48, tb("36", fill: navy))
  arr((4.02, ey), (4.75, ey), c: navy)
  content((4.38, ey + 0.13), tm("child", size: 4.6pt), anchor: "south")
  bx((5.75, ey), 1.9, 0.48, tm("\"age\": 36", size: 5.2pt))
  arr((6.72, ey), (7.45, ey), c: gold)
  bx((9.4, ey), 3.6, 0.48, [#tm("next(36)", size: 5.2pt, fill: gold) #t(" → the remaining fields", size: 5pt)], state: "sup")
  // decode lane
  content((0, 2.25), tb("Decode", size: 6.2pt, fill: heal), anchor: "west")
  let dy = 1.75
  bx((1.15, dy), 1.9, 0.48, tm("{\"age\": 36, …}", size: 5.2pt), state: "heal")
  arr((2.12, dy), (2.85, dy), c: heal)
  content((2.48, dy + 0.13), tm("find", size: 4.6pt), anchor: "south")
  bx((3.45, dy), 1.1, 0.48, tm("36", size: 5.2pt), state: "heal")
  arr((4.02, dy), (4.75, dy), c: heal)
  content((4.38, dy + 0.13), tm("child", size: 4.6pt), anchor: "south")
  bx((5.75, dy), 1.9, 0.48, tb("36 : Int", fill: heal), state: "heal")
  arr((6.72, dy), (7.45, dy), c: gold)
  bx((9.4, dy), 3.6, 0.48, [#tm("next(36)", size: 5.2pt, fill: gold) #t(" → … → success(User(…))", size: 5pt)], state: "sup")
  // shared continuation note
  content((9.4, 0.95), ti("the same continuation runs in both directions,"), anchor: "north")
  content((9.4, 0.7), ti("so a later field can be built from 36"), anchor: "north")
  content((3.45, 0.95), ti("refusal here carries the path"), anchor: "north")
  content((3.45, 0.7), tm("[Field(\"age\")]", size: 4.8pt, fill: crash), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Numbers
// ═════════════════════════════════════════════════════════════

#let chart-reach() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 3.4
  let w = 7.6
  let maxd = 26
  let X(d) = x0 + d / maxd * w
  content((0, 3.95), tb("How many decimal digits of an integer survive, by representation", size: 6.2pt, fill: navy), anchor: "west")
  let rows = (
    ("binary64 / JS Number", "exact up to 2⁵³ − 1", 15.95, crash),
    ("Number · small integer", "native Int, ≤ 15 digits", 15, navy),
    ("64-bit identifier", "e.g. a Snowflake ID", 19.27, slate),
    ("codec.int() on Erlang", "projection bound", 24, heal),
  )
  for (i, (name, sub, d, c)) in rows.enumerate() {
    let y = 3.3 - i * 0.62
    content((x0 - 0.15, y + 0.08), tb(name), anchor: "east")
    content((x0 - 0.15, y - 0.14), ti(sub, size: 4.8pt), anchor: "east")
    rect((x0, y - 0.18), (X(d), y + 0.18), fill: c.transparentize(25%), stroke: none, radius: (east: 0.04))
  }
  // Number: arbitrary, arrow off the axis
  let y = 3.3 - 4 * 0.62
  content((x0 - 0.15, y + 0.08), tb("codec.number() · Number"), anchor: "east")
  content((x0 - 0.15, y - 0.14), ti("exact; bounded by document bytes", size: 4.8pt), anchor: "east")
  rect((x0, y - 0.18), (X(25.3), y + 0.18), fill: gold.transparentize(25%), stroke: none)
  line((X(25.3), y), (X(26.2), y), stroke: 1.2pt + gold, mark: (end: "stealth", fill: gold, scale: 0.5))
  // axis
  let ya = 0.35
  line((x0, ya), (x0 + w, ya), stroke: 0.5pt + slate)
  for d in (0, 5, 10, 15, 20, 25) {
    line((X(d), ya), (X(d), ya - 0.07), stroke: 0.5pt + slate)
    line((X(d), ya + 0.02), (X(d), 3.55), stroke: (paint: mist.darken(5%), thickness: 0.4pt, dash: "dotted"))
    content((X(d), ya - 0.12), t(str(d), size: 4.8pt, fill: slate), anchor: "north")
  }
  content((x0 + w / 2, ya - 0.42), t("decimal digits", size: 4.8pt, fill: slate), anchor: "north")
  line((X(15.95), ya), (X(15.95), 3.6), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"))
  content((X(15.95) + 0.05, 3.72), t("9,007,199,254,740,991", size: 4.6pt, fill: crash), anchor: "west")
})

#let fig-projection() = {
  let ok = text(font: "DejaVu Sans Mono", size: 6pt, fill: heal)[✓]
  let no(why) = text(font: sans, size: 5.2pt, fill: crash, number-type: "lining")[× #why]
  set text(font: sans, size: 5.6pt, number-type: "lining")
  block(width: 100%, table(
    columns: (17%, 15%, 1fr, 1fr, 1fr),
    stroke: 0.4pt + mist.darken(12%),
    inset: (x: 4pt, y: 4pt),
    fill: (x, y) => if y == 0 { navy } else if x == 1 { heal-soft.lighten(40%) } else { none },
    table.header(
      text(fill: paper, font: sans-semi)[value],
      text(fill: paper, font: sans-semi)[schema accepts],
      text(fill: paper, font: sans-semi)[`to_int` (codec.int)],
      text(fill: paper, font: sans-semi)[`to_float` (rounded)],
      text(fill: paper, font: sans-semi)[`to_float_exact`],
    ),
    raw("0.5"), ok, no[FractionalInteger], ok, ok,
    raw("0.1"), ok, no[FractionalInteger], [#ok nearest binary64], no[FloatInexact],
    raw("9007199254740993"), ok, [#ok Erlang · #no[JavaScript]], [#ok rounds to …992], no[FloatInexact],
    raw("1e30"), ok, no[more than 24 digits], [#ok nearest binary64], no[FloatInexact],
  ))
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — Admission
// ═════════════════════════════════════════════════════════════

#let fig-duplicates() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((5.7, 3.9), 5.0, 0.48, tm("{\"amount\": 100, \"amount\": 700}", size: 6pt, fill: ink), state: "ghost")
  let readers = (
    (1.3, "last pair wins", "most parsers per Seriot;\nserde_json Value", "700", "ok"),
    (4.4, "first pair wins", "Erlang json:decode;\nGo jsonparser", "100", "ok"),
    (7.3, "error on a field", "serde derive for structs", "duplicate field", "off"),
    (10.1, "refuse the document", "JSON Blueprint, I-JSON", "DuplicateObjectKey", "heal"),
  )
  for (x, title, who, out, st) in readers {
    line((5.7, 3.66), (x, 2.95), stroke: 0.5pt + slate.lighten(20%), mark: arrow-mark(slate))
    bx((x, 2.65), 2.45, 0.5, tb(title, fill: S(st).text), state: st)
    for (k, l) in who.split("\n").enumerate() {
      content((x, 2.2 - k * 0.22), ti(l, size: 4.8pt), anchor: "north")
    }
    bx((x, 1.25), 2.2, 0.42, tm(out, size: 5.4pt, fill: if st == "heal" { heal } else if st == "off" { slate } else { crash }),
      state: if st == "ok" { "crash" } else { st })
  }
  content((2.85, 0.7), ti("two readers of one text disagree on the amount", fill: crash))
  content((8.7, 0.7), ti("no reader sees a value it cannot trust", fill: heal))
})

#let fig-admission() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let stages = (
    ("bytes", "≤ 1 MiB", "ByteLimitExceeded"),
    ("grammar", "native parser", "NativeSyntax …"),
    ("names and depth", "≤ 128 levels", ""),
    ("typed decode", "built-in codecs", "DecodeError(path)"),
  )
  let w = 2.3
  for (i, (name, sub, err)) in stages.enumerate() {
    let x = 1.25 + i * 2.95
    bx((x, 2.3), w, 0.62, [#tb(name, fill: navy) \ #t(sub, size: 4.8pt, fill: slate)])
    step(i + 1, (x - w / 2 + 0.05, 2.62))
    if i < 3 { arr((x + w / 2 + 0.02, 2.3), (x + w / 2 + 0.63, 2.3), c: heal) }
    arr((x, 1.98), (x, 1.45), c: crash)
    if i == 2 {
      bx((x, 1.15), w, 0.56, [#tm("DuplicateObjectKey", size: 4.6pt, fill: crash) \ #tm("DepthLimitExceeded", size: 4.6pt, fill: crash)], state: "crash")
    } else {
      bx((x, 1.2), w, 0.42, tm(err, size: 4.6pt, fill: crash), state: "crash")
    }
  }
  content((0.05, 3.2), tm("text", size: 5.4pt, fill: ink), anchor: "west")
  arr((0.45, 3.2), (1.05, 2.63), c: slate)
  bx((10.1, 3.25), 1.6, 0.42, tb("a  or  Value", fill: heal), state: "heal")
  arr((10.1, 2.62), (10.1, 3.03), c: heal)
  content((5.7, 0.5), ti("each stage refuses before the next one runs; no typed callback sees a document that failed a bound"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Absent, null, value
// ═════════════════════════════════════════════════════════════

#let fig-three-states() = {
  let no(why) = text(font: mono, size: 5pt, fill: crash)[× #why]
  let ok(v) = text(font: mono, size: 5pt, fill: heal)[#v]
  set text(font: sans, size: 5.6pt, number-type: "lining")
  block(width: 100%, table(
    columns: (27%, 1fr, 1fr, 1fr, 21%),
    stroke: 0.4pt + mist.darken(12%),
    inset: (x: 4pt, y: 4.5pt),
    fill: (x, y) => if y == 0 { navy } else if x == 0 { gold-soft.lighten(40%) } else { none },
    table.header(
      text(fill: paper, font: sans-semi)[field codec],
      text(fill: paper, font: sans-semi)[member absent],
      text(fill: paper, font: sans-semi)[`"w": null`],
      text(fill: paper, font: sans-semi)[`"w": "x"`],
      text(fill: paper, font: sans-semi)[schema of `w`],
    ),
    raw("field(w, string())"), no[MissingField], no[ExpectedString], ok[\"x\"], [required, `string`],
    raw("optional_field(w, string())"), ok[None], no[ExpectedString], ok[Some(\"x\")], [not required, `string`],
    raw("field(w, nullable(string()))"), no[MissingField], ok[None], ok[Some(\"x\")], [required, `anyOf [null, string]`],
    raw("optional_field(w, nullable(…))"), ok[None], ok[Some(None)], ok[Some(Some(\"x\"))], [not required, `anyOf [null, string]`],
  ))
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Closed shapes and tagged unions
// ═════════════════════════════════════════════════════════════

#let fig-unknown() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((5.75, 3.95), 4.6, 0.46, tm("{\"name\": \"Ada\", \"nmae\": \"Ada L.\"}", size: 5.6pt, fill: ink), state: "ghost")
  content((5.75, 3.5), ti("a known field and a misspelt one"), anchor: "north")
  let cols = (
    (1.4, "ignore", "ok", "nmae is dropped unseen", ("serde default", "Aeson default", "Elm Json.Decode", "Pydantic default", "Ecto cast")),
    (4.3, "strip", "sup", "parsed value omits nmae", ("Zod object default", "io-ts exact / strict")),
    (7.2, "preserve", "heal", "nmae kept for re-send", ("Protocol Buffers", "Pydantic allow", "Zod looseObject")),
    (10.1, "reject", "crash", "the document is refused", ("serde deny_unknown_fields", "Aeson rejectUnknownFields", "Zod strictObject", "Pydantic forbid", "JSON Blueprint records")),
  )
  for (x, title, st, what, who) in cols {
    line((5.75, 3.25), (x, 2.95), stroke: 0.5pt + slate.lighten(20%), mark: arrow-mark(slate))
    bx((x, 2.7), 2.5, 0.44, tb(title, size: 6pt, fill: S(st).text), state: st)
    content((x, 2.36), ti(what, size: 4.8pt), anchor: "north")
    for (k, l) in who.enumerate() {
      content((x, 1.9 - k * 0.27), t(l, size: 5pt, fill: ink.lighten(15%)), anchor: "north")
    }
  }
})

#let fig-envelopes() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let rows = (
    ("JSON Blueprint", "{\"tag\": \"circle\", \"value\": 2}", "{\"tag\": \"empty\"}", "sup"),
    ("serde, external (default)", "{\"Circle\": 2}", "\"Empty\"", "ok"),
    ("serde, adjacent", "{\"t\": \"Circle\", \"c\": 2}", "{\"t\": \"Empty\"}", "ok"),
    ("Aeson, default", "{\"tag\": \"Circle\", \"contents\": 2}", "{\"tag\": \"Empty\"}", "ok"),
  )
  content((2.6, 3.35), tb("payload variant", size: 5.8pt, fill: slate), anchor: "west")
  content((7.6, 3.35), tb("unit variant", size: 5.8pt, fill: slate), anchor: "west")
  for (i, (who, a, b, st)) in rows.enumerate() {
    let y = 2.85 - i * 0.55
    content((2.4, y), tb(who, fill: if st == "sup" { gold.darken(15%) } else { navy }), anchor: "east")
    bx((4.85, y), 4.7, 0.38, tm(a, size: 5.2pt, fill: ink), state: if st == "sup" { "sup" } else { "ghost" })
    bx((9.25, y), 3.6, 0.38, tm(b, size: 5.2pt, fill: ink), state: if st == "sup" { "sup" } else { "ghost" })
  }
  content((9.25, 0.75), ti("a unit variant refuses value, even null"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Schema projection and the finite profile
// ═════════════════════════════════════════════════════════════

#let fig-load() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let stages = (
    ("parse within limits", "InvalidJson"),
    ("$schema is 2020-12", "UnsupportedDialect"),
    ("every keyword", none),
    ("definition invariants", "InvalidDefinition"),
    ("normalize", none),
  )
  let w = 2.05
  for (i, (name, err)) in stages.enumerate() {
    let x = 1.1 + i * 2.3
    bx((x, 3.7), w, 0.5, t(name, size: 5.2pt, fill: navy))
    step(i + 1, (x - w / 2 + 0.05, 3.95))
    if i < 4 { arr((x + w / 2 + 0.02, 3.7), (x + w / 2 + 0.23, 3.7), c: heal) }
    if err != none {
      arr((x, 3.44), (x, 3.16), c: crash)
      bx((x, 2.95), w, 0.38, tm(err, size: 4.6pt, fill: crash), state: "crash")
    }
  }
  let xc = 1.1 + 4 * 2.3
  arr((xc, 3.44), (xc, 3.16), c: heal)
  bx((xc, 2.95), w, 0.38, tb("Contract", fill: heal), state: "heal")
  // keyword classification panel under stage 3
  rect((0.6, 0.15), (10.6, 2.4), radius: 0.1, fill: mist.lighten(45%), stroke: 0.5pt + mist.darken(15%))
  line((1.1 + 2 * 2.3, 3.44), (1.1 + 2 * 2.3, 2.4), stroke: 0.6pt + slate, mark: arrow-mark(slate))
  content((0.8, 2.15), tb("what a keyword can be", size: 5.4pt, fill: slate), anchor: "west")
  let kinds = (
    ("annotation", "title, default, examples, $comment", "dropped after a type check", slate),
    ("profile keyword", "type, properties, minimum, oneOf", "interpreted", heal),
    ("wrong keyword type", "\"minimum\": \"3\"", "MalformedDocument", crash),
    ("outside the profile", "format, pattern, $ref, open object", "UnsupportedDocument", crash),
  )
  for (i, (k, ex, out, c)) in kinds.enumerate() {
    let y = 1.75 - i * 0.43
    content((0.8, y), tb(k, size: 5.2pt, fill: ink), anchor: "west")
    content((3.0, y), tm(ex, size: 4.9pt, fill: navy), anchor: "west")
    arr((7.0, y), (7.4, y), c: c)
    content((7.5, y), t(out, size: 5.2pt, fill: c), anchor: "west")
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Contracts and witnesses
// ═════════════════════════════════════════════════════════════

#let fig-witness() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let lanes = ((0.95, "Application", "ok"), (3.85, "value.parse", "ok"), (6.75, "Contract", "sup"), (9.85, "Codec(Args)", "heal"))
  for (x, name, st) in lanes {
    let s = S(st)
    rect((x - 0.85, 4.25), (x + 0.85, 4.7), radius: 0.08, fill: s.fill, stroke: 0.7pt + s.stroke)
    content((x, 4.475), tb(name, fill: s.text))
    line((x, 4.25), (x, 0.1), stroke: (paint: slate, thickness: 0.5pt, dash: "dashed"))
  }
  let msg(y, a, b, label, c: navy, dashed: false) = {
    line((a, y), (b, y), stroke: (paint: c, thickness: 0.7pt, dash: if dashed { "dashed" } else { none }), mark: arrow-mark(c))
    content(((a + b) / 2, y + 0.07), t(label, size: 4.9pt, fill: c), anchor: "south")
  }
  msg(3.85, 0.95, 3.85, "text, limits")
  msg(3.35, 3.85, 0.95, "Value", dashed: true)
  msg(2.85, 0.95, 6.75, "validate(contract, value)")
  msg(2.35, 6.75, 0.95, "ValidatedValue (value + accepting schema)", c: heal, dashed: true)
  msg(1.75, 0.95, 6.75, "decode(codec, witness)")
  // compare box
  rect((7.0, 1.4), (9.0, 1.95), radius: 0.06, fill: gold-soft, stroke: 0.5pt + gold)
  content((8.0, 1.8), t("normalized shapes", size: 4.8pt))
  content((8.0, 1.56), t("equal?", size: 4.8pt))
  msg(0.95, 6.75, 9.85, "yes: codec.decode(value)", c: heal)
  msg(0.5, 9.85, 0.95, "Args, or a native conversion failure", c: heal, dashed: true)
  content((6.68, 1.22), t("no: ContractMismatch", size: 4.8pt, fill: crash), anchor: "east")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Codecs that travel
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Evolution
// ═════════════════════════════════════════════════════════════

#let fig-evolution() = {
  let ok = text(font: "DejaVu Sans Mono", size: 6pt, fill: heal)[✓]
  let no(why) = text(font: mono, size: 5pt, fill: crash)[× #why]
  set text(font: sans, size: 5.6pt, number-type: "lining")
  block(width: 100%, table(
    columns: (30%, 1fr, 1fr),
    stroke: 0.4pt + mist.darken(12%),
    inset: (x: 4pt, y: 4.5pt),
    fill: (x, y) => if y == 0 { navy } else if x == 0 { gold-soft.lighten(40%) } else { none },
    table.header(
      text(fill: paper, font: sans-semi)[change made by the new writer],
      text(fill: paper, font: sans-semi)[new reader, old data (backward)],
      text(fill: paper, font: sans-semi)[old reader, new data (forward)],
    ),
    [add an optional field], ok, no[UnknownField],
    [add a required field], no[MissingField], no[UnknownField],
    [remove an optional field], [#ok if absent · #no[UnknownField] if present], ok,
    [add an enum label], ok, no[UnknownEnumLabel],
    [add a union variant], ok, no[UnknownTag],
    [widen an integer range], ok, no[IntegerOutsideRange],
  ))
}


// Where JSON boundaries sit in a typical deployment
#let fig-deploy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the service
  rect((3.6, 0.7), (7.9, 3.7), radius: 0.15, fill: navy-soft.lighten(45%), stroke: 0.7pt + navy)
  content((5.75, 3.48), tb("Gleam service", size: 6pt, fill: navy))
  bx((5.75, 2.2), 2.3, 1.0, [#tb("typed core", fill: navy) \ #t("Order, User, Args …", size: 4.8pt, fill: slate) \ #t("no JSON in here", size: 4.8pt, fill: slate)])
  // codec gates on the edge
  let gate(pos) = {
    let (x, y) = pos
    line((x, y + 0.2), (x + 0.2, y), (x, y - 0.2), (x - 0.2, y), close: true, fill: gold-soft, stroke: 0.6pt + gold)
  }
  let ext = (
    ((1.3, 3.0), (3.6, 3.0), "HTTP request body", "client"),
    ((1.3, 1.4), (3.6, 1.4), "queue / job payload", "broker"),
    ((10.2, 3.0), (7.9, 3.0), "tool call arguments", "LLM / MCP"),
    ((10.2, 1.4), (7.9, 1.4), "stored JSON document", "database"),
  )
  for (p, g, label, who) in ext {
    bx(p, 2.2, 0.72, [#t(label, size: 5pt, fill: ink) \ #ti(who, size: 4.6pt)], state: "ghost")
    let (px, py) = p
    let (gx, gy) = g
    let from = if px < gx { px + 1.1 } else { px - 1.1 }
    arr((from, py), (gx, gy), c: slate)
    gate(g)
    let iy = if gy > 2 { 2.45 } else { 1.95 }
    let inner = if px < gx { (4.6, iy) } else { (6.9, iy) }
    arr(g, inner, c: heal)
  }
  // schema published
  bx((5.75, 4.55), 4.6, 0.45, [#tb("schema", fill: heal) #t(" → OpenAPI, tool declarations, peers", size: 5pt)], state: "heal")
  line((5.75, 3.7), (5.75, 4.32), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((5.75, 0.35), ti("each diamond is one codec: it decodes on the way in, encodes on the way out, and describes the shape"))
})

#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
