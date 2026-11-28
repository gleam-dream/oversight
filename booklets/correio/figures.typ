// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local vocabulary ─────────────────────────────────────────

// A rounded box centred at pos, with a bold title and an optional subtitle
#let card(pos, w, h, title, sub: none, state: "ok", size: 5.6pt, name: none) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(state)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: 0.07,
    fill: s.fill, stroke: stk(state), name: name)
  if sub == none {
    content(pos, tb(title, size: size, fill: s.text))
  } else {
    content((x, y + 0.11), tb(title, size: size, fill: s.text))
    content((x, y - 0.13), ti(sub, size: 4.8pt, fill: s.text))
  }
}

#let arr(a, b, c: slate, w: 0.6pt, dash: none) = cetz.draw.line(a, b,
  stroke: (paint: c, thickness: w, dash: dash), mark: arrow-mark(c))

#let step(n, pos) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: gold, stroke: none)
  content(pos, tb(str(n), size: 4.8pt, fill: paper))
}

// A coloured outcome chip as plain Typst
#let chip(body, c, soft) = box(inset: (x: 4pt, y: 2.6pt), radius: 2pt, fill: soft,
  stroke: 0.5pt + c, text(font: sans-semi, size: 5.4pt, fill: c, number-type: "lining", body))
#let ok-chip(body) = chip(body, heal, heal-soft)
#let bad-chip(body) = chip(body, crash, crash-soft)
#let warn-chip(body) = chip(body, gold.darken(10%), gold-soft)
#let info-chip(body) = chip(body, navy, navy-soft)

// A sequence-diagram lane head and lifeline
#let lane(x, top, bottom, title, sub: none, state: "ok", w: 1.6) = {
  import cetz.draw: *
  card((x, top), w, if sub == none { 0.4 } else { 0.52 }, title, sub: sub, state: state, size: 5.4pt)
  line((x, top - 0.28), (x, bottom), stroke: (paint: slate.lighten(20%), thickness: 0.45pt, dash: "dashed"))
}

// A labelled message arrow between two lanes at height y
#let msg(x1, x2, y, label, c: navy, dash: none, mono: true, above: true) = {
  import cetz.draw: *
  line((x1, y), (x2, y), stroke: (paint: c, thickness: 0.6pt, dash: dash), mark: arrow-mark(c))
  let mid = ((x1 + x2) / 2, y + if above { 0.04 } else { -0.04 })
  let body = if mono { tm(label, size: 4.9pt, fill: c) } else { t(label, size: 4.9pt, fill: c) }
  content(mid, body, anchor: if above { "south" } else { "north" })
}

// A note box beside a lifeline
#let note(pos, body, c: slate, anchor: "west") = cetz.draw.content(pos,
  box(inset: (x: 3pt, y: 2pt), radius: 1.5pt, fill: paper, stroke: 0.4pt + c.lighten(30%),
    t(body, size: 4.8pt, fill: c)), anchor: anchor)

// ═════════════════════════════════════════════════════════════
//  COVER ART: envelopes travelling along a route of relays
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
  let hops = ((14, 58), (44, 92), (76, 70), (108, 98), (136, 64))
  let route = 0.6pt + gold.lighten(20%).transparentize(30%)
  for i in range(hops.len() - 1) {
    line(hops.at(i), hops.at(i + 1), stroke: (paint: gold.lighten(20%).transparentize(30%), thickness: 0.6pt, dash: "dashed"))
  }
  let glow(p, r, c) = {
    for k in range(4) {
      circle(p, radius: r + (4 - k) * 1.1, fill: c.transparentize(88% + k * 2%), stroke: none)
    }
  }
  for (i, p) in hops.enumerate() {
    let c = if i == hops.len() - 1 { heal.lighten(30%) } else { rgb("#9fb6d4") }
    glow(p, 2.2, c)
    circle(p, radius: 2.2, fill: c, stroke: none)
  }
  // an envelope in flight between the second and third relay
  let env(p, w, h) = {
    let (x, y) = p
    rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), fill: paper, stroke: 0.6pt + gold)
    line((x - w / 2, y + h / 2), (x, y - h / 8), (x + w / 2, y + h / 2), stroke: 0.6pt + gold)
  }
  env((60, 81), 9, 6)
  env((122, 81), 7, 4.6)
  // a padlock over the first hop: the submission is encrypted
  let (lx, ly) = (29, 80)
  arc((lx, ly + 1.6), start: 0deg, stop: 180deg, radius: 1.8, anchor: "origin", stroke: 0.8pt + gold)
  rect((lx - 2.6, ly - 2.2), (lx + 2.6, ly + 1.6), radius: 0.5, fill: gold, stroke: none)
  // a checkmark at the end: one confirmed consumption
  line((131.5, 64), (134.5, 61), (140.5, 68), stroke: 1pt + paper)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — How email travels
// ═════════════════════════════════════════════════════════════

#let fig-path() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // responsibility brackets
  let bracket(x1, x2, y, label, c) = {
    line((x1, y - 0.1), (x1, y), (x2, y), (x2, y - 0.1), stroke: 0.6pt + c)
    content(((x1 + x2) / 2, y + 0.06), t(label, size: 4.9pt, fill: c), anchor: "south")
  }
  bracket(0.1, 3.85, 2.75, "one exchange: what Correio observes", navy)
  bracket(2.45, 6.2, 3.2, "the provider's queue and retries", gold.darken(10%))
  bracket(6.85, 10.75, 2.75, "the recipient's domain", slate)

  card((0.85, 1.2), 1.5, 0.62, "Application", sub: "Correio sender", state: "dark")
  card((3.15, 2.0), 1.4, 0.62, "Submission", sub: "MSA · 587 / 465")
  card((3.15, 0.4), 1.4, 0.62, "HTTP API", sub: "Postmark /email")
  card((5.35, 1.2), 1.35, 0.62, "Outbound MTA", sub: "provider queue", state: "sup")
  card((7.75, 1.2), 1.4, 0.62, "Receiving MX", sub: "recipient domain")
  card((9.95, 1.2), 1.55, 0.62, "Mailbox", sub: "MDA · webmail", state: "heal")

  arr((1.62, 1.4), (2.43, 1.85), c: navy)
  content((1.85, 1.86), tm("SMTP+TLS", size: 4.8pt), anchor: "south-east")
  arr((1.62, 1.0), (2.43, 0.55), c: navy)
  content((1.85, 0.56), tm("HTTPS", size: 4.8pt), anchor: "north-east")
  arr((3.87, 1.85), (4.66, 1.42))
  arr((3.87, 0.55), (4.66, 0.98))
  arr((6.05, 1.2), (7.03, 1.2))
  content((6.54, 1.25), tm("port 25", size: 4.8pt), anchor: "south")
  arr((8.47, 1.2), (9.15, 1.2))
  // asynchronous bounce
  bezier((7.75, 0.88), (5.35, 0.88), (7.4, 0.2), (5.7, 0.2),
    stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"), mark: arrow-mark(crash))
  content((6.52, 0.26), t("later: a bounce to the envelope sender", size: 4.8pt, fill: crash), anchor: "north")
  content((3.15, -0.08), t("Accepted means this hop said yes", size: 4.8pt, fill: heal), anchor: "north")
})

// The envelope and the content, side by side
#let fig-envelope() = {
  let line-of(body, fill: ink) = text(font: mono, size: 5.4pt, fill: fill, number-type: "lining", body)
  let panel(title, sub, c, rows) = box(width: 100%, inset: 7pt, radius: 3pt, fill: paper, stroke: 0.6pt + c, {
    set par(leading: 0.5em, justify: false, first-line-indent: 0pt)
    align(left, tb(title, size: 6.2pt, fill: c))
    v(-3pt)
    align(left, ti(sub, size: 5pt))
    v(1pt)
    align(left, rows)
  })
  grid(columns: (1fr, 1.25fr), column-gutter: 10pt,
    panel("Envelope", "SMTP commands · RFC 5321", navy, [
      #line-of("MAIL FROM:<bounces@example.com>")\
      #line-of("RCPT TO:<alice@example.com>")\
      #line-of("RCPT TO:<bob@example.com>")\
      #box(fill: gold-soft, outset: (x: 1.5pt, y: 1.5pt), line-of("RCPT TO:<audit@example.com>"))\
      #v(3pt)
      #t("Who receives a copy, and where a bounce goes.", size: 5pt, fill: slate)\
      #t("The audit address is a blind copy: it is here only.", size: 5pt, fill: gold.darken(15%))
    ]),
    panel("Content", "header fields and body · RFC 5322", heal, [
      #line-of("From: Correio Store <hello@example.com>")\
      #line-of("To: alice@example.com")\
      #line-of("Cc: bob@example.com")\
      #line-of(fill: crash)[#strike[Bcc: audit\@example.com]] #t("never written", size: 4.8pt, fill: crash)\
      #line-of("Subject: Your order")\
      #line-of("Date: Sat, 28 Nov 2026 10:02:11 +0000")\
      #line-of("Message-ID: <…@correio.invalid>")\
      #line-of("MIME-Version: 1.0")\
      #line-of("Content-Type: multipart/alternative; …", fill: slate)\
      #line-of("(blank line, then the MIME body)", fill: slate)
    ]),
  )
}

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — The message and MIME
// ═════════════════════════════════════════════════════════════

#let fig-mime-tree() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let part(pos, w, title, sub, state: "ok") = card(pos, w, 0.56, title, sub: sub, state: state, size: 5.3pt)
  part((5.4, 3.3), 2.6, "multipart/mixed", "the whole message", state: "dark")
  part((2.8, 2.15), 2.6, "multipart/alternative", "one content, two forms", state: "sup")
  part((8.4, 2.15), 2.4, "application/pdf", "disposition: attachment")
  part((1.3, 0.95), 2.2, "text/plain", "first: the fallback")
  part((4.3, 0.95), 2.4, "multipart/related", "HTML and what it shows", state: "sup")
  part((3.15, -0.25), 2.2, "text/html", "last: preferred")
  part((5.65, -0.25), 2.3, "image/png", "inline · Content-ID: logo")
  let tie2(a, b) = line(a, b, stroke: 0.55pt + slate.lighten(25%))
  tie2((5.4, 3.02), (2.8, 2.43)); tie2((5.4, 3.02), (8.4, 2.43))
  tie2((2.8, 1.87), (1.3, 1.23)); tie2((2.8, 1.87), (4.3, 1.23))
  tie2((4.3, 0.67), (3.15, 0.03)); tie2((4.3, 0.67), (5.65, 0.03))
  // annotation: cid reference
  bezier((4.27, -0.25), (4.5, -0.25), (4.35, -0.65), (4.45, -0.65), stroke: (paint: gold, thickness: 0.5pt))
  content((4.4, -0.72), tm("<img src=\"cid:logo\">", size: 4.8pt, fill: gold.darken(15%)), anchor: "north")
  content((8.4, 1.62), t("each leaf carries its own", size: 4.8pt, fill: slate), anchor: "north")
  content((8.4, 1.38), t("Content-Type and transfer", size: 4.8pt, fill: slate), anchor: "north")
  content((8.4, 1.14), t("encoding; a boundary line", size: 4.8pt, fill: slate), anchor: "north")
  content((8.4, 0.9), t("separates siblings", size: 4.8pt, fill: slate), anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — Securing the hop
// ═════════════════════════════════════════════════════════════

#let fig-strip() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let (xc, xm, xs) = (1.1, 5.5, 9.9)
  let top = 3.95
  let bottom = -0.2
  lane(xc, top, bottom, "Client", state: "dark", w: 1.3)
  lane(xm, top, bottom, "Attacker on path", state: "crash", w: 1.9)
  lane(xs, top, bottom, "Server", w: 1.3)
  msg(xs, xm, 3.4, "250-STARTTLS  250 AUTH", c: slate.darken(10%))
  msg(xm, xc, 3.4, "250 AUTH", c: crash)
  content((xm + 0.1, 3.2), t("deletes one line", size: 4.8pt, fill: crash), anchor: "north-west")
  // opportunistic branch
  rect((0.25, 2.55), (10.85, 1.3), radius: 0.08, fill: crash-soft.transparentize(40%), stroke: none)
  content((0.35, 2.48), tb("Opportunistic client", size: 5.3pt, fill: crash), anchor: "north-west")
  msg(xc, xm, 2.0, "AUTH PLAIN dXNlcjpwYXNz", c: crash)
  msg(xm, xs, 2.0, "AUTH PLAIN …", c: crash)
  content((xc + 0.1, 1.45), t("no TLS offered, so it continues in cleartext:", size: 4.8pt, fill: crash), anchor: "west")
  content((xm + 0.3, 1.45), t("password and message are readable on path", size: 4.8pt, fill: crash), anchor: "west")
  // required branch
  rect((0.25, 1.15), (10.85, -0.1), radius: 0.08, fill: heal-soft.transparentize(30%), stroke: none)
  content((0.35, 1.08), tb("STARTTLS required (Correio)", size: 5.3pt, fill: heal), anchor: "north-west")
  line((xc, 0.6), (xc + 0.9, 0.6), stroke: 0.6pt + heal)
  content((xc + 0.95, 0.6), tm("×", size: 7pt, fill: heal), anchor: "west")
  content((xc + 1.25, 0.6), t("no STARTTLS in the reply: close before AUTH, MAIL or DATA", size: 4.9pt, fill: heal), anchor: "west")
  content((xc + 1.25, 0.25), tm("NotSent(TransportSecurity)", size: 4.9pt, fill: heal), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — What a send can know
// ═════════════════════════════════════════════════════════════

#let fig-phases() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let segs = (
    ("connect", 0.9), ("TLS", 0.8), ("AUTH", 0.8), ("MAIL", 0.8), ("RCPT ×n", 1.1), ("DATA", 0.8),
    ("bytes", 1.3), ("final dot", 0.9), ("await 250", 1.5), ("QUIT", 1.1),
  )
  let x = 0.4
  let y = 2.2
  let xs = ()
  for (i, (label, w)) in segs.enumerate() {
    let fill = if i < 6 { navy-soft } else if i < 9 { crash-soft } else { mist }
    let st = if i < 6 { navy } else if i < 9 { crash } else { slate }
    rect((x, y), (x + w, y + 0.42), fill: fill, stroke: 0.5pt + st)
    content((x + w / 2, y + 0.21), t(label, size: 4.9pt, fill: st.darken(10%)))
    xs.push((x, x + w))
    x += w
  }
  // the moment content is requested
  let xp = xs.at(6).at(0)
  line((xp, y + 0.42), (xp, y + 0.95), stroke: 0.7pt + gold)
  content((xp, y + 1.0), t("the first byte of content leaves the client: from here on, it may have been delivered", size: 4.9pt, fill: gold.darken(15%)), anchor: "south")
  // outcome row: interruption
  let band(x1, x2, yy, label, c, soft) = {
    rect((x1, yy), (x2, yy + 0.36), radius: 0.06, fill: soft, stroke: 0.5pt + c)
    content(((x1 + x2) / 2, yy + 0.18), tb(label, size: 5pt, fill: c))
  }
  content((0.4, 1.75), t("If the exchange stops here (timeout, lost socket, crash):", size: 4.9pt, fill: slate), anchor: "west")
  band(xs.at(0).at(0), xs.at(5).at(1), 1.2, "NotSent: nothing reached the server's queue", heal, heal-soft)
  band(xs.at(6).at(0), xs.at(8).at(1), 1.2, "OutcomeUnknown", crash, crash-soft)
  band(xs.at(9).at(0), xs.at(9).at(1), 1.2, "Accepted", heal, heal-soft)
  content((0.4, 0.85), t("If the server answers with a code:", size: 4.9pt, fill: slate), anchor: "west")
  band(xs.at(2).at(0), xs.at(2).at(1), 0.3, "535", heal, heal-soft)
  content(((xs.at(2).at(0) + xs.at(2).at(1)) / 2, 0.22), t("auth failed", size: 4.8pt, fill: heal), anchor: "north")
  band(xs.at(3).at(0), xs.at(5).at(1), 0.3, "4yz / 5yz", gold.darken(10%), gold-soft)
  content(((xs.at(3).at(0) + xs.at(5).at(1)) / 2, 0.22), t("Rejected(Temporary | Permanent)", size: 4.8pt, fill: gold.darken(15%)), anchor: "north")
  band(xs.at(8).at(0), xs.at(8).at(1), 0.3, "4yz/5yz: Rejected", gold.darken(10%), gold-soft)
  band(xs.at(9).at(0), xs.at(9).at(1), 0.3, "250", heal, heal-soft)
  content((xs.at(9).at(1), 0.22), t("then QUIT; its errors are ignored", size: 4.8pt, fill: heal), anchor: "north-east")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Deliverability
// ═════════════════════════════════════════════════════════════

#let fig-alignment() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the message in the middle
  rect((3.7, 0.1), (7.3, 3.2), radius: 0.1, fill: paper, stroke: 0.6pt + slate)
  content((5.5, 3.02), tb("One received message", size: 5.6pt), anchor: "north")
  let field(y, label, value, c) = {
    content((3.85, y), t(label, size: 4.8pt, fill: slate), anchor: "west")
    content((3.85, y - 0.24), tm(value, size: 5pt, fill: c), anchor: "west")
  }
  field(2.55, "envelope sender (Return-Path)", "bounces@mail.example.com", navy)
  field(1.85, "DKIM-Signature tags", "d=example.com; s=pm2026", gold.darken(15%))
  field(1.15, "From header (what the reader sees)", "hello@example.com", heal)
  content((5.5, 0.28), t("connecting IP 203.0.113.9", size: 4.8pt, fill: slate))
  // SPF
  card((1.7, 2.4), 3.2, 0.62, "SPF · RFC 7208", sub: "TXT at mail.example.com lists the IP")
  arr((3.68, 2.4), (3.33, 2.4), c: navy)
  content((1.7, 1.88), ok-chip[pass for mail.example.com], anchor: "north")
  // DKIM
  card((1.7, 0.85), 3.2, 0.62, "DKIM · RFC 6376", sub: "key at pm2026._domainkey.example.com", state: "sup")
  arr((3.68, 1.62), (3.33, 0.98), c: gold)
  content((1.7, 0.33), ok-chip[pass for example.com], anchor: "north")
  // DMARC
  card((9.4, 1.65), 2.7, 0.62, "DMARC · RFC 9989", sub: "policy at _dmarc.example.com", state: "heal")
  arr((7.32, 1.65), (8.03, 1.65), c: heal)
  content((9.4, 2.4), t("Is either pass aligned with", size: 4.8pt, fill: heal), anchor: "south")
  content((9.4, 2.17), t("the From domain example.com?", size: 4.8pt, fill: heal), anchor: "south")
  content((9.4, 1.17), t("DKIM: d=example.com · strict match", size: 4.8pt, fill: heal), anchor: "north")
  content((9.4, 0.93), t("SPF: mail.example.com · relaxed match", size: 4.8pt, fill: heal), anchor: "north")
  content((9.4, 0.55), ok-chip[DMARC pass], anchor: "north")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — After acceptance
// ═════════════════════════════════════════════════════════════

#let fig-bounce() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // time axis
  line((0.3, 0.0), (10.9, 0.0), stroke: 0.5pt + slate, mark: arrow-mark(slate))
  content((10.9, -0.08), t("time", size: 4.8pt, fill: slate), anchor: "north-east")
  for (x, l) in ((0.9, "send"), (2.9, "+ seconds"), (6.2, "+ minutes to days"), (9.4, "next send")) {
    line((x, 0.0), (x, -0.07), stroke: 0.5pt + slate)
    content((x, -0.1), t(l, size: 4.8pt, fill: slate), anchor: "north")
  }
  let ev(pos, body, c, soft, w: 2.2) = {
    let (x, y) = pos
    rect((x - w / 2, y - 0.22), (x + w / 2, y + 0.22), radius: 0.06, fill: soft, stroke: 0.5pt + c)
    content(pos, t(body, size: 4.9pt, fill: c.darken(10%)))
  }
  // row 1: synchronous refusal
  content((0.3, 2.85), tb("Refused in the exchange", size: 5.3pt, fill: gold.darken(15%)), anchor: "west")
  ev((0.9, 2.35), "submit", navy, navy-soft, w: 1.0)
  arr((1.42, 2.35), (1.98, 2.35))
  ev((3.15, 2.35), "550 5.1.1 · ErrorCode 406", gold.darken(10%), gold-soft, w: 2.3)
  arr((4.32, 2.35), (4.88, 2.35))
  ev((6.0, 2.35), "Rejected(Permanent)", gold.darken(10%), gold-soft, w: 2.2)
  content((7.2, 2.35), t("returned at once", size: 4.8pt, fill: slate), anchor: "west")
  // row 2: asynchronous bounce
  content((0.3, 1.55), tb("Accepted, then bounced", size: 5.3pt, fill: crash), anchor: "west")
  ev((0.9, 1.05), "submit", navy, navy-soft, w: 1.0)
  arr((1.42, 1.05), (1.98, 1.05))
  ev((2.9, 1.05), "Accepted(receipt)", heal, heal-soft, w: 1.8)
  line((3.82, 1.05), (4.72, 1.05), stroke: (paint: slate, thickness: 0.5pt, dash: "dotted"))
  ev((6.1, 1.05), "DSN or webhook names the send", crash, crash-soft, w: 2.7)
  arr((7.47, 1.05), (8.22, 1.05), c: crash)
  ev((9.4, 1.05), "address suppressed", crash, crash-soft, w: 2.3)
  arr((9.4, 1.29), (9.4, 2.12), c: gold)
  content((9.3, 1.72), t("the next send to it is refused", size: 4.8pt, fill: gold.darken(15%)), anchor: "east")
  content((2.9, 0.62), tm("message_id · provider_id", size: 4.8pt, fill: heal), anchor: "south")
  content((6.1, 0.62), t("matched by the same identifiers", size: 4.8pt, fill: crash), anchor: "south")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Captured mail
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Passwordless authentication
// ═════════════════════════════════════════════════════════════

#let fig-flow() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let xs = (0.7, 3.3, 6.1, 8.25, 10.2)
  let top = 6.2
  let bottom = 0.0
  // ownership shading behind the Correio lanes
  rect((5.2, top + 0.42), (9.1, bottom), radius: 0.1, fill: navy-soft.transparentize(55%), stroke: none)
  content((7.15, top + 0.47), t("Correio", size: 4.9pt, fill: navy), anchor: "south")
  lane(xs.at(0), top, bottom, "Browser", w: 1.3, state: "ghost")
  lane(xs.at(1), top, bottom, "Application", sub: "accounts, sessions", w: 1.7, state: "sup")
  lane(xs.at(2), top, bottom, "passwordless", sub: "Service(a)", w: 1.6)
  lane(xs.at(3), top, bottom, "Store", sub: "memory · Postgres", w: 1.5)
  lane(xs.at(4), top, bottom, "Sender → inbox", sub: "delivery", w: 1.5)
  let m(a, b, y, l, c: navy, dash: none) = msg(xs.at(a), xs.at(b), y, l, c: c, dash: dash)
  m(0, 1, 5.55, "POST /login (email)")
  note((xs.at(1) + 0.08, 5.2), "rate limit · account lookup", c: gold.darken(15%))
  m(1, 2, 4.85, "issue(…, MagicLink)")
  m(2, 3, 4.5, "now(), issue(cmd)")
  m(2, 1, 4.15, "Challenge(id, answer)", c: heal, dash: "dashed")
  m(1, 4, 3.8, "sender(message with link)")
  m(1, 0, 3.45, "202, same for all", c: slate)
  m(4, 0, 3.05, "user opens the link", c: gold.darken(15%), dash: "dashed")
  m(0, 1, 2.7, "GET /login?id&answer")
  note((xs.at(1) + 0.08, 2.4), "record pending · redirect", c: gold.darken(15%))
  m(0, 1, 2.0, "POST /confirm + CSRF")
  m(1, 2, 1.65, "verify(id, dest, answer)")
  m(2, 3, 1.3, "lock, time, consume")
  m(2, 1, 0.95, "Verified evidence", c: heal, dash: "dashed")
  note((xs.at(1) + 0.08, 0.6), "publish session, keyed by verification_id", c: gold.darken(15%))
  m(1, 0, 0.25, "Set-Cookie: session", c: slate)
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Challenge design
// ═════════════════════════════════════════════════════════════

// Probability that an online guesser succeeds against one challenge
#let chart-entropy() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 3.7
  let w = 6.8
  let lo = -12
  let hi = 0
  let X(e) = x0 + (e - lo) / (hi - lo) * w
  let rows = (
    ("6-digit code", "100 guesses (NIST ceiling)", calc.log(1e-4, base: 10), gold.darken(10%), "1 in 10,000"),
    ("6-digit code", "5 guesses (Correio default)", calc.log(5e-6, base: 10), navy, "1 in 200,000"),
    ("8-digit code", "5 guesses", calc.log(5e-8, base: 10), navy, "1 in 20 million"),
    ("10-digit code", "5 guesses", calc.log(5e-10, base: 10), navy, "1 in 2 billion"),
  )
  let ya = 0.3
  line((x0, ya), (x0 + w, ya), stroke: 0.5pt + slate)
  for e in range(lo, hi + 1, step: 2) {
    let x = X(e)
    line((x, ya), (x, ya - 0.07), stroke: 0.5pt + slate)
    line((x, ya + 0.02), (x, 3.3), stroke: (paint: mist.darken(5%), thickness: 0.4pt, dash: "dotted"))
    content((x, ya - 0.1), t(if e == 0 { "1" } else { "10" + super(str(e)) }, size: 4.8pt, fill: slate), anchor: "north")
  }
  content((x0 + w / 2, ya - 0.42), t("chance that one challenge falls to guessing before its attempt budget runs out", size: 4.8pt, fill: slate), anchor: "north")
  for (i, (name, sub, e, c, lab)) in rows.enumerate() {
    let y = 2.95 - i * 0.55
    content((x0 - 0.12, y + 0.08), tb(name), anchor: "east")
    content((x0 - 0.12, y - 0.14), ti(sub, size: 4.8pt), anchor: "east")
    // bars grow from the left (tiny) to the probability
    rect((x0, y - 0.17), (X(e), y + 0.17), fill: c.transparentize(25%), stroke: none, radius: (east: 0.04))
    content((X(e) + 0.1, y), tb(lab, size: 5pt, fill: c), anchor: "west")
  }
  // magic link off the scale
  let y = 2.95 - 4 * 0.55
  content((x0 - 0.12, y + 0.08), tb("magic link"), anchor: "east")
  content((x0 - 0.12, y - 0.14), ti("256 random bits, 5 guesses", size: 4.8pt), anchor: "east")
  line((x0 + 0.05, y), (x0 + 0.9, y), stroke: (paint: heal, thickness: 0.7pt, dash: "dashed"), mark: (start: "stealth", fill: heal, scale: 0.5))
  content((x0 + 1.0, y), tb("about 10⁻⁷⁶: far off the left edge", size: 5pt, fill: heal), anchor: "west")
})

// Anatomy of the stored verifier
#let fig-verifier() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // token
  content((0.1, 3.35), tb("A random token: challenge id and magic-link answer", size: 5.6pt, fill: navy), anchor: "west")
  for k in range(16) {
    rect((0.1 + k * 0.17, 2.75), (0.25 + k * 0.17, 3.0), fill: navy.transparentize(40% + calc.rem(k * 37, 50) * 1%), stroke: none)
  }
  content((1.5, 2.65), t("32 bytes from a cryptographic generator (shown: 16)", size: 4.8pt, fill: slate), anchor: "north")
  arr((2.95, 2.88), (3.6, 2.88), c: navy)
  content((3.7, 2.88), tm("rN5o8kq…Z0_wQ", size: 5.4pt, fill: navy), anchor: "west")
  content((3.7, 2.62), t("base64url, no padding: always 43 characters", size: 4.8pt, fill: slate), anchor: "west")
  content((7.1, 2.88), t("An email code is 6 to 10 digits instead.", size: 4.8pt, fill: slate), anchor: "west")
  // HMAC
  content((0.1, 2.1), tb("The verifier that the store keeps instead of the answer", size: 5.6pt, fill: heal), anchor: "west")
  let fields = (
    ("fixed version label", "domain", 2.65),
    ("example-app", "scope", 1.45),
    ("login", "purpose", 0.85),
    ("id (43)", "challenge", 1.05),
    ("alice@example.com", "destination", 2.15),
    ("answer", "secret", 0.95),
  )
  let x = 0.1
  for (val, lab, w) in fields {
    let secret = lab == "secret"
    rect((x, 1.2), (x + 0.22, 1.6), fill: gold-soft, stroke: 0.4pt + gold)
    content((x + 0.11, 1.4), tm("n", size: 4.8pt, fill: gold.darken(20%)))
    rect((x + 0.22, 1.2), (x + w, 1.6), fill: if secret { crash-soft } else { paper }, stroke: 0.4pt + if secret { crash } else { slate })
    content((x + 0.22 + (w - 0.22) / 2, 1.4), tm(val, size: 4.8pt, fill: if secret { crash } else { ink }))
    content((x + w / 2, 1.12), t(lab, size: 4.8pt, fill: slate), anchor: "north")
    x += w + 0.05
  }
  content((0.1, 0.72), t("each field is preceded by its byte length as a 32-bit integer, so no two field lists encode alike", size: 4.8pt, fill: gold.darken(15%)), anchor: "west")
  // key and hmac
  card((1.2, 0.0), 2.2, 0.5, "application key", sub: "32–4096 random bytes", state: "sup")
  card((5.0, 0.0), 2.0, 0.5, "HMAC-SHA-256", state: "dark")
  arr((2.32, 0.0), (3.98, 0.0), c: gold)
  arr((5.0, 0.62), (5.0, 0.27), c: slate)
  arr((6.02, 0.0), (6.95, 0.0), c: heal)
  content((7.0, 0.1), tm("64 hex characters", size: 5.2pt, fill: heal), anchor: "west")
  content((7.0, -0.16), t("the row stores this; the answer is never persisted", size: 4.8pt, fill: heal), anchor: "west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — One consumption
// ═════════════════════════════════════════════════════════════

// Sampling time before the lock versus after it
#let fig-cas() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let col(x0, title, c, steps, bad) = {
    content((x0 + 2.45, 3.75), tb(title, size: 5.8pt, fill: c), anchor: "south")
    line((x0 + 0.3, 3.55), (x0 + 0.3, 0.0), stroke: 0.6pt + slate, mark: arrow-mark(slate))
    content((x0 + 0.22, 0.1), t("time", size: 4.8pt, fill: slate), anchor: "east")
    for (y, n, label) in steps {
      step(n, (x0 + 0.3, y))
      content((x0 + 0.55, y), t(label, size: 5pt), anchor: "west")
    }
  }
  // left: caller samples time, then waits
  col(0.1, "Time read by the caller", crash, (
    (3.3, 1, "t = now()  → before expiry"),
    (2.85, 2, "wait for the row (another verify holds it)"),
    (1.1, 3, "lock acquired; compare t < expires_at: true"),
    (0.6, 4, "compare-and-set active → consumed"),
  ), true)
  rect((0.55, 2.62), (5.2, 1.3), radius: 0.06, fill: crash-soft.transparentize(40%), stroke: none)
  content((2.85, 1.55), t("the challenge expires while the caller waits", size: 4.8pt, fill: crash), anchor: "north")
  content((2.85, 0.15), bad-chip[expired answer accepted], anchor: "north")
  // right: semantic operation
  col(5.6, "Time read by the store, under the lock", heal, (
    (3.3, 1, "verify(command) sent to the store"),
    (2.85, 2, "wait for the row lock"),
    (1.1, 3, "lock held; t = store clock  → after expiry"),
    (0.6, 4, "verify_row(row, command, t)"),
  ), false)
  rect((6.05, 2.62), (10.7, 1.3), radius: 0.06, fill: mist.transparentize(30%), stroke: none)
  content((8.35, 1.55), t("the challenge expires during this wait too", size: 4.8pt, fill: slate), anchor: "north")
  content((8.35, 0.15), ok-chip[Refused(Expired)], anchor: "north")
  // expiry line across both columns, drawn over the shading
  line((0.1, 1.95), (10.9, 1.95), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"))
  content((5.35, 2.0), tm("expires_at", size: 4.8pt, fill: crash), anchor: "south")
})

// Recovering a committed verification
#let fig-recovery() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let (xa, xs, xd) = (1.0, 5.3, 9.7)
  let top = 4.75
  let bottom = 0.0
  lane(xa, top, bottom, "Application", state: "sup", w: 1.5)
  lane(xs, top, bottom, "Verifier", w: 1.6)
  lane(xd, top, bottom, "Store", w: 1.3)
  msg(xa, xs, 4.15, "verify(id, dest, answer)")
  msg(xs, xd, 3.8, "Verify(command: c1)")
  note((xd - 0.1, 3.42), "lock · time t₀ · Spent(c1, t₀) · commit", c: heal, anchor: "east")
  msg(xd, xs, 3.0, "reply lost", c: crash, dash: "dashed")
  content((xs + 0.25, 3.0), tb("×", size: 8pt, fill: crash))
  msg(xs, xa, 2.6, "VerifyUnknown(recovery)", c: crash)
  note((xa + 0.1, 2.25), "keep the handle; do not ask again", c: gold.darken(15%))
  msg(xa, xs, 1.85, "recover_verify(recovery)")
  msg(xs, xd, 1.5, "the same Verify(command: c1)")
  note((xd - 0.1, 1.12), "Spent by c1: return its receipt", c: heal, anchor: "east")
  msg(xd, xs, 0.7, "Receipt(authenticated_at: t₀)", c: heal, dash: "dashed")
  msg(xs, xa, 0.3, "Ok(Verified)", c: heal)
  // contrast
  content((xa - 0.6, -0.15), t("A fresh verify would carry a new command c2. The row is Spent by c1, so c2 is refused with Consumed and receives no evidence.", size: 4.8pt, fill: slate), anchor: "north-west")
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 11 — Links in a hostile inbox
// ═════════════════════════════════════════════════════════════

#let fig-scanner() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let ev(pos, body, state, w: 2.0) = {
    let (x, y) = pos
    let s = S(state)
    rect((x - w / 2, y - 0.25), (x + w / 2, y + 0.25), radius: 0.06, fill: s.fill, stroke: stk(state))
    content(pos, t(body, size: 4.9pt, fill: s.text))
  }
  // row 1: GET consumes
  content((0.1, 2.75), tb("The link itself signs in", size: 5.6pt, fill: crash), anchor: "west")
  ev((1.25, 2.2), "scanner GETs the link", "ghost", w: 2.2)
  arr((2.37, 2.2), (2.83, 2.2))
  ev((3.85, 2.2), "challenge consumed", "crash", w: 1.95)
  arr((4.84, 2.2), (5.3, 2.2))
  ev((6.35, 2.2), "user clicks later", "ok", w: 1.9)
  arr((7.32, 2.2), (7.78, 2.2))
  ev((9.3, 2.2), "Refused(Consumed)", "crash", w: 2.9)
  content((3.85, 1.88), t("the scanner, not the user, holds a session", size: 4.8pt, fill: crash), anchor: "north")
  // row 2: landing and confirmation
  content((0.1, 1.2), tb("Landing page, then an intentional POST (the demo)", size: 5.6pt, fill: heal), anchor: "west")
  ev((1.25, 0.65), "scanner GETs the link", "ghost", w: 2.2)
  arr((2.37, 0.65), (2.83, 0.65))
  ev((3.85, 0.65), "nothing consumed", "heal", w: 1.95)
  arr((4.84, 0.65), (5.3, 0.65))
  ev((6.35, 0.65), "user: GET, then POST", "ok", w: 1.9)
  arr((7.32, 0.65), (7.78, 0.65))
  ev((9.3, 0.65), "verify → session", "heal", w: 2.9)
  content((3.85, 0.33), t("no cookie, no CSRF token, no POST", size: 4.8pt, fill: heal), anchor: "north")
  content((9.3, 0.33), t("Origin, CSRF token and browser cookie checked", size: 4.8pt, fill: heal), anchor: "north")
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))
