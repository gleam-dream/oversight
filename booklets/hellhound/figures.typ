// ─────────────────────────────────────────────────────────────
//  Figures: every diagram, chart, and drawing in the Hellhound booklet
// ─────────────────────────────────────────────────────────────
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: diagram, node, edge
#import "../shared/theme.typ": *
#import "../shared/drawing.typ": *

// ── Local primitives ─────────────────────────────────────────

// A labelled box between two corners, in one of the shared states
#let bx(p1, p2, st: "ok", dash: false, r: 0.08, w: 0.6pt) = {
  import cetz.draw: *
  let s = S(st)
  rect(p1, p2, radius: r, fill: s.fill,
    stroke: if dash { (paint: s.stroke, thickness: w, dash: "dashed") } else { w + s.stroke })
}

// A centred two-line label (title and an optional subtitle)
#let lab(pos, title, sub: none, st: "ok", size: 5.6pt) = {
  import cetz.draw: *
  let s = S(st)
  if sub == none {
    content(pos, tb(title, size: size, fill: s.text))
  } else {
    let (x, y) = pos
    content((x, y + 0.11), tb(title, size: size, fill: s.text))
    content((x, y - 0.13), ti(sub, size: 4.9pt, fill: s.text))
  }
}

// An arrow between two points
#let arr(a, b, c: slate, dash: false, w: 0.6pt, both: false) = {
  import cetz.draw: *
  let st = if dash { (paint: c, thickness: w, dash: "dashed") } else { w + c }
  if both {
    line(a, b, stroke: st, mark: (start: "stealth", end: "stealth", fill: c, scale: 0.5))
  } else {
    line(a, b, stroke: st, mark: arrow-mark(c))
  }
}

// Text on a paper patch, so it can sit on top of a line
#let patch(pos, body, anchor: "center") = cetz.draw.content(pos, anchor: anchor,
  box(fill: paper, inset: (x: 1.6pt, y: 1.2pt), body))

// A sequence-diagram participant header with its lifeline
#let lane(x, top, bottom, name, sub: none, st: "ok", w: 1.9) = {
  import cetz.draw: *
  bx((x - w / 2, top), (x + w / 2, top + 0.55), st: st)
  lab((x, top + 0.275), name, sub: sub, st: st)
  line((x, top), (x, bottom), stroke: (paint: slate, thickness: 0.45pt, dash: "dashed"))
}

// A sequence message: label sits above the arrow
#let msg(y, x1, x2, body, c: navy, dash: false, below: none) = {
  import cetz.draw: *
  arr((x1, y), (x2, y), c: c, dash: dash)
  content(((x1 + x2) / 2, y + 0.03), anchor: "south", box(fill: paper, inset: (x: 1.5pt, y: 0.6pt), t(body, size: 5pt, fill: c)))
  if below != none {
    content(((x1 + x2) / 2, y - 0.05), anchor: "north", box(fill: paper, inset: (x: 1.5pt, y: 0.6pt), ti(below, size: 4.8pt)))
  }
}

// A numbered step marker
#let step(n, pos, c: gold) = {
  import cetz.draw: *
  circle(pos, radius: 0.15, fill: c, stroke: none)
  content(pos, tb(str(n), size: 4.9pt, fill: paper))
}

// A state bubble for state machines
#let state(name, pos, body, st: "ok", w: 1.7, h: 0.5) = {
  import cetz.draw: *
  let (x, y) = pos
  let s = S(st)
  rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), radius: h / 2,
    fill: s.fill, stroke: stk(st), name: name)
  content(pos, tb(body, size: 5.5pt, fill: s.text))
}

// ═════════════════════════════════════════════════════════════
//  COVER ART
// ═════════════════════════════════════════════════════════════

#let cover-art() = cetz.canvas(length: 1mm, {
  import cetz.draw: *
  let seed = 11
  for i in range(150) {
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
      circle(p, radius: r + (4 - k) * 1.2, fill: c.transparentize(88% + k * 2%), stroke: none)
    }
  }
  // three token segments, linked like a chain: header · payload · signature
  let segs = (((22, 70), rgb("#9fb6d4")), ((76, 70), gold), ((130, 70), heal.lighten(30%)))
  for (i, (p, c)) in segs.enumerate() {
    if i > 0 {
      let (q, _) = segs.at(i - 1)
      line((q.at(0) + 14, q.at(1)), (p.at(0) - 14, p.at(1)), stroke: 0.6pt + gold.lighten(20%).transparentize(30%))
      circle(((q.at(0) + p.at(0)) / 2, 70), radius: 1.4, fill: gold, stroke: none)
    }
    glow(p, 7, c)
    rect((p.at(0) - 12, p.at(1) - 7), (p.at(0) + 12, p.at(1) + 7), radius: 2, fill: c.transparentize(15%), stroke: none)
    for k in range(3) {
      rect((p.at(0) - 8, p.at(1) + 3 - k * 3), (p.at(0) + 8 - k * 3, p.at(1) + 4 - k * 3), radius: 0.5,
        fill: rgb("#121d2e").transparentize(40%), stroke: none)
    }
  }
  // a gate arch over the middle segment
  arc((76, 70), start: 10deg, stop: 170deg, radius: 26, anchor: "origin",
    stroke: (paint: gold.transparentize(45%), thickness: 0.6pt, dash: "dotted"))
  arc((76, 70), start: 20deg, stop: 160deg, radius: 34, anchor: "origin",
    stroke: (paint: gold.transparentize(65%), thickness: 0.4pt))
})

// Small token emblem for the title page
#let mini-token() = cetz.canvas(length: 0.9cm, {
  import cetz.draw: *
  let parts = (("header", "ok"), ("claims", "sup"), ("signature", "heal"))
  for (i, (name, st)) in parts.enumerate() {
    let x = i * 2.2
    bx((x, 0), (x + 1.9, 0.6), st: st)
    lab((x + 0.95, 0.3), name, st: st, size: 5.2pt)
    if i < 2 { content((x + 2.05, 0.3), tb(".", size: 9pt, fill: gold)) }
  }
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 1 — Roles
// ═════════════════════════════════════════════════════════════

#let fig-roles() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // four roles
  bx((0, 3.3), (3.3, 4.4), st: "ghost")
  lab((1.65, 3.85), "Resource owner", sub: "OIDC: the end-user", st: "ghost")
  bx((7.7, 3.3), (11, 4.4), st: "ok")
  lab((9.35, 3.85), "Client", sub: "OIDC: the relying party", st: "ok")
  bx((0, 0), (3.3, 1.1), st: "sup")
  lab((1.65, 0.55), "Authorization server", sub: "OIDC: the OpenID provider", st: "sup")
  bx((7.7, 0), (11, 1.1), st: "heal")
  lab((9.35, 0.55), "Resource server", sub: "the API that holds the data", st: "heal")
  // relations
  arr((3.35, 3.85), (7.65, 3.85), c: slate)
  patch((5.5, 3.85), t("uses the application", size: 5pt, fill: slate))
  arr((1.65, 3.25), (1.65, 1.15), c: gold, both: true)
  patch((1.65, 2.2), t("signs in, consents", size: 5pt, fill: gold.darken(10%)))
  arr((7.75, 3.28), (3.3, 1.15), c: navy, both: true)
  patch((5.55, 2.25), t("code → tokens (back channel)", size: 5pt, fill: navy))
  arr((9.35, 3.25), (9.35, 1.15), c: heal)
  patch((9.35, 2.2), t("Authorization: Bearer …", size: 5pt, fill: heal))
  arr((7.65, 0.55), (3.35, 0.55), c: slate, dash: true)
  patch((5.5, 0.55), t("keys (JWKS) or introspection", size: 5pt, fill: slate))
  // Hellhound roles
  content((9.35, 4.62), anchor: "south", t("Hellhound: relying party · service client", size: 4.9pt, fill: gold.darken(15%), style: "italic"))
  content((9.35, -0.18), anchor: "north", t("Hellhound: resource-server validator", size: 4.9pt, fill: gold.darken(15%), style: "italic"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 2 — Tokens
// ═════════════════════════════════════════════════════════════

#let fig-jws() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // the compact string
  let segs = (
    (0, 3.3, "ok", "eyJhbGciOiJSUzI1NiIs…"),
    (3.6, 7.5, "sup", "eyJpc3MiOiJodHRwczovL2xv…"),
    (7.8, 11.1, "heal", "kQ3xT0…f9Q"),
  )
  for (x1, x2, st, s) in segs {
    bx((x1, 3.55), (x2, 4.05), st: st)
    content(((x1 + x2) / 2, 3.8), tm(s, size: 5pt, fill: S(st).text))
  }
  content((3.45, 3.8), tb(".", size: 9pt, fill: gold))
  content((7.65, 3.8), tb(".", size: 9pt, fill: gold))
  content((0, 4.3), anchor: "west", tb("Compact serialization (RFC 7515 §7.1)", size: 5.8pt, fill: navy))
  // signing input bracket
  line((0, 3.42), (7.5, 3.42), stroke: 0.5pt + gold, mark: (start: "|", end: "|", fill: gold, scale: 0.4))
  content((3.6, 3.3), anchor: "north", t("signing input", size: 4.9pt, fill: gold.darken(10%)))
  // decoded panels
  let panel(x1, x2, st, title, lines) = {
    bx((x1, 0), (x2, 2.7), st: st, dash: false)
    content((x1 + 0.15, 2.5), anchor: "west", tb(title, size: 5.4pt, fill: S(st).text))
    for (i, l) in lines.enumerate() {
      content((x1 + 0.2, 2.15 - i * 0.27), anchor: "west", tm(l, size: 4.9pt, fill: ink))
    }
  }
  panel(0, 3.3, "ok", "Protected header", ("{", "  \"alg\": \"RS256\",", "  \"kid\": \"k1\",", "  \"typ\": \"JWT\"", "}"))
  panel(3.6, 7.5, "sup", "Payload: the claims", ("{", "  \"iss\": \"https://login…\",", "  \"sub\": \"248289761001\",", "  \"aud\": \"app\",", "  \"exp\": 1795900000,", "  \"iat\": 1795899700,", "  \"nonce\": \"n-0S6…\"", "}"))
  panel(7.8, 11.1, "heal", "Signature", ())
  content((9.45, 1.75), t("RSASSA-PKCS1-v1_5", size: 5pt, fill: heal))
  content((9.45, 1.5), t("with SHA-256, over the", size: 5pt, fill: heal))
  content((9.45, 1.25), t("signing input, using the", size: 5pt, fill: heal))
  content((9.45, 1.0), t("provider's private key", size: 5pt, fill: heal))
  content((9.45, 0.5), ti("verified with the public JWK", size: 4.8pt))
  content((9.45, 0.28), ti("whose kid is \"k1\"", size: 4.8pt))
  for (x, xx) in ((1.65, 1.65), (5.55, 5.55), (9.45, 9.45)) {
    arr((x, 3.52), (xx, 2.75), c: slate.lighten(20%))
  }
})

// Algorithm confusion: who chooses the algorithm
// Unknown kid: one fetch per cooldown
// ═════════════════════════════════════════════════════════════
//  CHAPTER 3 — The code flow
// ═════════════════════════════════════════════════════════════

#let fig-code-flow() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let (b, a, p) = (1.0, 5.6, 10.2)
  let top = 7.2
  let bottom = -0.25
  lane(b, top, bottom, "Browser", st: "ghost")
  lane(a, top, bottom, "Application", sub: "with Hellhound", st: "ok")
  lane(p, top, bottom, "Provider", sub: "authorize · token", st: "sup")
  // front / back channel shading labels
  msg(6.75, b, a, [GET /login])
  msg(6.2, a, b, [303 to authorize · Set-Cookie: sealed login], c: navy, dash: true)
  msg(5.55, b, p, [GET /authorize?response_type=code&client_id&redirect_uri], c: slate,
    below: [scope=openid · state · nonce · code_challenge (S256)])
  // self note at provider
  rect((p - 0.95, 4.45), (p + 0.95, 4.95), radius: 0.06, fill: gold-soft, stroke: 0.5pt + gold)
  content((p, 4.7), t("person signs in, consents", size: 4.8pt, fill: ink))
  msg(4.05, p, b, [303 to redirect_uri?code&state&iss], c: slate, dash: true)
  msg(3.45, b, a, [GET /callback?code&state&iss · Cookie: sealed login])
  rect((a - 0.95, 2.45), (a + 0.95, 3.05), radius: 0.06, fill: navy-soft, stroke: 0.5pt + navy)
  content((a, 2.84), t("open cookie, check state,", size: 4.7pt, fill: navy))
  content((a, 2.64), t("issuer, client, expiry", size: 4.7pt, fill: navy))
  msg(2.05, a, p, [POST /token: code · code_verifier · client auth], c: gold.darken(10%))
  msg(1.45, p, a, [id_token · access_token · refresh_token], c: gold.darken(10%), dash: true)
  content((a + 2.3, 0.95), ti("verify ID token, install custody", size: 4.8pt))
  msg(0.45, a, b, [302 · app session cookie · login cookie expired], c: navy, dash: true)
  // channel labels
  content((-0.15, 4.5), anchor: "east", angle: 90deg, t("front channel: through the browser", size: 4.8pt, fill: slate))
  for (n, y) in ((1, 6.75), (2, 6.2), (3, 5.55), (4, 4.05), (5, 3.45), (6, 2.05), (7, 1.45), (8, 0.45)) {
    step(n, (0.25, y), c: if n in (6, 7) { gold } else { slate })
  }
})

#let fig-pkce() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // derivation
  content((0, 4.5), anchor: "west", tb("At login start", size: 6pt, fill: navy))
  bx((0, 3.5), (3.4, 4.1), st: "ok")
  content((1.7, 3.88), t("code_verifier · 32 random bytes", size: 4.9pt, fill: navy))
  content((1.7, 3.66), tm("AAECAwQFBgcI…GxwdHh8", size: 4.7pt))
  arr((3.45, 3.8), (4.35, 3.8), c: navy)
  content((3.9, 3.95), anchor: "south", t("SHA-256", size: 4.6pt, fill: navy))
  content((3.9, 3.65), anchor: "north", t("base64url", size: 4.6pt, fill: navy))
  bx((4.4, 3.5), (7.8, 4.1), st: "sup")
  content((6.1, 3.88), t("code_challenge (S256)", size: 4.9pt, fill: ink))
  content((6.1, 3.66), tm("6oZqdX5MOLq_qBJ8…-Rev_9A", size: 4.7pt))
  arr((7.85, 3.8), (8.8, 3.8), c: gold)
  bx((8.85, 3.5), (11.1, 4.1), st: "sup")
  content((9.97, 3.8), t("authorization request", size: 4.9pt, fill: ink))
  content((1.7, 3.3), anchor: "north", ti("kept by the client: sealed in the login cookie", size: 4.7pt))
  content((9.97, 3.3), anchor: "north", ti("only the hash travels", size: 4.7pt))
  // redemption: attacker vs client
  content((0, 2.5), anchor: "west", tb("At the token endpoint", size: 6pt, fill: navy))
  bx((0, 1.3), (4.6, 2.0), st: "crash")
  content((2.3, 1.78), t("attacker holds an intercepted code", size: 5pt, fill: crash))
  content((2.3, 1.52), tm("code=SplxlOBeZQ, no verifier", size: 4.7pt, fill: crash))
  arr((4.65, 1.65), (6.35, 1.65), c: crash)
  bx((0, 0.1), (4.6, 0.8), st: "heal")
  content((2.3, 0.58), t("client redeems its own code", size: 5pt, fill: heal))
  content((2.3, 0.32), tm("code + code_verifier", size: 4.7pt, fill: heal))
  arr((4.65, 0.45), (6.35, 0.45), c: heal)
  bx((6.4, 0.1), (8.6, 2.0), st: "sup")
  content((7.5, 1.35), t("provider checks", size: 5pt, fill: ink))
  content((7.5, 1.1), tm("S256(verifier)", size: 4.8pt))
  content((7.5, 0.88), tm("= challenge ?", size: 4.8pt))
  arr((8.65, 1.65), (9.35, 1.65), c: crash)
  content((9.4, 1.65), anchor: "west", t("invalid_grant", size: 5pt, fill: crash))
  arr((8.65, 0.45), (9.35, 0.45), c: heal)
  content((9.4, 0.45), anchor: "west", t("tokens", size: 5pt, fill: heal))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 4 — The pending login
// ═════════════════════════════════════════════════════════════

#let fig-store-vs-cookie() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // left: server store
  content((2.6, 4.75), tb("A shared server-side store", size: 6.2pt, fill: crash))
  bx((0.4, 1.0), (4.8, 3.5), st: "off")
  content((2.6, 3.3), t("bounded pending-login store", size: 5pt, fill: slate))
  for i in range(8) {
    for j in range(5) {
      let x = 0.65 + i * 0.52
      let y = 1.25 + j * 0.38
      rect((x, y), (x + 0.42, y + 0.28), radius: 0.03, fill: crash-soft, stroke: 0.4pt + crash.lighten(30%))
    }
  }
  for k in range(6) {
    arr((0.2 + k * 0.75, 4.35), (0.6 + k * 0.7, 3.55), c: crash.lighten(20%), w: 0.45pt)
  }
  content((2.6, 4.42), anchor: "south", ti("anonymous GET /login, ~84 per second", size: 4.8pt, fill: crash))
  bx((0.9, 0.0), (4.3, 0.6), st: "crash")
  content((2.6, 0.3), t("honest login refused: store full", size: 5pt, fill: crash))
  arr((2.6, 0.98), (2.6, 0.64), c: crash)
  line((5.55, 0), (5.55, 4.8), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
  // right: sealed cookies
  content((8.5, 4.75), tb("Each browser carries its own login", size: 6.2pt, fill: heal))
  bx((6.6, 1.0), (10.4, 2.0), st: "heal")
  content((8.5, 1.62), t("server: no state per login", size: 5.2pt, fill: heal))
  content((8.5, 1.36), ti("only the sealing key ring", size: 4.8pt, fill: heal))
  let browsers = ((6.7, 3.2), (7.9, 3.2), (9.1, 3.2))
  for (i, (x, y)) in browsers.enumerate() {
    rect((x, y), (x + 1.0, y + 0.75), radius: 0.06, fill: paper, stroke: 0.5pt + slate)
    content((x + 0.5, y + 0.58), t("browser", size: 4.6pt, fill: slate))
    rect((x + 0.15, y + 0.12), (x + 0.85, y + 0.4), radius: 0.03, fill: gold-soft, stroke: 0.4pt + gold)
    content((x + 0.5, y + 0.26), t("sealed", size: 4.4pt, fill: gold.darken(20%)))
    arr((x + 0.5, y - 0.03), (x + 0.5, 2.05), c: heal, w: 0.45pt)
  }
  content((8.5, 3.0), anchor: "north", ti("cookie returns with the callback", size: 4.6pt, fill: heal))
  bx((6.9, 0.0), (10.1, 0.6), st: "heal")
  content((8.5, 0.3), t("a flood fills nothing; logins complete", size: 5pt, fill: heal))
})

// How long it takes a flood to fill a bounded store
// The login cookie, dissected
// ═════════════════════════════════════════════════════════════
//  CHAPTER 5 — Verification and caches
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 6 — Custody
// ═════════════════════════════════════════════════════════════

// ═════════════════════════════════════════════════════════════
//  CHAPTER 7 — Refresh
// ═════════════════════════════════════════════════════════════

#let fig-lost-response() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let panel(x0, title, c) = content((x0 + 2.6, 5.15), tb(title, size: 6pt, fill: c))
  panel(0, "Retry on any failure", crash)
  panel(5.9, "Preserve the uncertainty", heal)
  for x0 in (0, 5.9) {
    lane(x0 + 0.9, 4.25, 0.0, "Client", st: "ok", w: 1.5)
    lane(x0 + 4.3, 4.25, 0.0, "Provider", st: "sup", w: 1.5)
    msg(3.85, x0 + 0.9, x0 + 4.3, [refresh_token = RT1])
    content((x0 + 4.4, 3.5), anchor: "west", t("rotates: RT2", size: 4.6pt, fill: gold.darken(10%)))
    line((x0 + 4.3, 3.25), (x0 + 2.6, 3.25), stroke: 0.6pt + slate, mark: none)
    content((x0 + 2.45, 3.25), tb("×", size: 8pt, fill: crash))
    content((x0 + 2.6, 3.07), anchor: "north", ti("response lost: MaybeSent", size: 4.6pt, fill: crash))
  }
  // naive
  msg(2.35, 0.9, 4.3, [retry: refresh_token = RT1], c: crash)
  content((4.4, 2.0), anchor: "west", t("RT1 reused:", size: 4.6pt, fill: crash))
  content((4.4, 1.78), anchor: "west", t("revoke family", size: 4.6pt, fill: crash))
  msg(1.35, 4.3, 0.9, [invalid_grant], c: crash, dash: true)
  bx((0.1, 0.25), (5.1, 0.75), st: "crash")
  content((2.6, 0.5), t("RT2 revoked too: the person is signed out", size: 4.9pt, fill: crash))
  // hellhound
  bx((6.05, 1.85), (9.25, 2.65), st: "ok")
  content((7.65, 2.42), t("generation quarantined", size: 4.9pt, fill: navy))
  content((7.65, 2.15), t("RT1 is never sent again", size: 4.9pt, fill: navy))
  bx((6.0, 0.25), (11.0, 0.75), st: "heal")
  content((8.5, 0.5), t("RefreshQuarantined → Reauthenticate, on purpose", size: 4.9pt, fill: heal))
  arr((7.65, 1.82), (7.65, 0.8), c: heal)
  line((5.55, 0), (5.55, 5.3), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
})

#let fig-refresh-states() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  state("idle", (1.2, 2.4), "idle", st: "ok", w: 1.5)
  state("out", (5.4, 2.4), "outstanding", st: "sup", w: 1.9)
  state("orph", (9.6, 3.9), "orphaned", st: "off", w: 1.6)
  state("quar", (9.6, 2.4), "quarantined", st: "crash", w: 1.9)
  state("rev", (9.6, 0.9), "revoked", st: "crash", w: 1.6)
  // idle -> outstanding
  arr((1.95, 2.55), (4.45, 2.55), c: gold)
  content((3.2, 2.62), anchor: "south", t("confirmed reservation", size: 4.8pt, fill: gold.darken(10%)))
  // outstanding -> idle
  arr((4.45, 2.25), (1.95, 2.25), c: heal)
  content((3.2, 2.18), anchor: "north", t("publication, or proven NotSent,", size: 4.8pt, fill: heal))
  content((3.2, 1.95), anchor: "north", t("429, a §5.2 refusal", size: 4.8pt, fill: heal))
  // outstanding -> quarantined
  arr((6.35, 2.4), (8.65, 2.4), c: crash)
  content((7.5, 2.47), anchor: "south", t("MaybeSent · bad response", size: 4.8pt, fill: crash))
  // outstanding -> revoked
  arr((6.1, 2.15), (8.85, 1.0), c: crash)
  content((7.15, 1.35), anchor: "north", t("invalid_grant", size: 4.8pt, fill: crash))
  // outstanding -> orphaned
  arr((6.1, 2.65), (8.85, 3.8), c: slate, dash: true)
  content((7.2, 3.45), anchor: "south", t("lease expired", size: 4.8pt, fill: slate))
  // orphaned -> idle (own publication)
  bezier((8.8, 4.05), (1.2, 2.7), (5, 4.9), (1.6, 4.2), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((4.5, 4.45), anchor: "south", t("its own late publication", size: 4.8pt, fill: heal))
  // orphaned -> revoked
  bezier((10.45, 3.75), (10.45, 1.05), (11.2, 3.0), (11.2, 1.8), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  content((11.25, 2.4), anchor: "west", angle: 90deg, t("own rejection", size: 4.6pt, fill: crash))
  content((5.4, 0.35), ti("quarantined and revoked are terminal for the generation; the caller signs in again", size: 4.8pt))
})

#let fig-single-flight() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  // requests
  let reqs = (("R1", "node A", 4.0), ("R2", "node A", 3.2), ("R3", "node B", 2.4), ("R4", "node B", 1.6))
  for (name, node, y) in reqs {
    circle((0.6, y), radius: 0.26, fill: navy-soft, stroke: 0.6pt + navy)
    content((0.6, y), tb(name, size: 5pt, fill: navy))
    content((0.6, y - 0.28), anchor: "north", ti(node, size: 4.4pt))
  }
  // custody record
  bx((3.6, 1.3), (6.2, 4.3), st: "sup")
  content((4.9, 4.05), tb("custody record", size: 5.4pt, fill: ink))
  content((4.9, 3.75), t("revision 7 · version 41", size: 4.8pt, fill: ink))
  // R1 reserves
  arr((0.9, 4.0), (3.55, 3.4), c: gold)
  content((1.25, 4.12), anchor: "west", t("write if version is 41", size: 4.6pt, fill: gold.darken(15%)))
  content((4.9, 3.35), t("Written → R1 dispatches", size: 4.8pt, fill: heal))
  // others conflict
  for y in (3.2, 2.4, 1.6) {
    arr((0.9, y), (3.55, y - 0.2), c: slate.lighten(10%))
  }
  content((4.9, 2.75), t("VersionConflict", size: 4.8pt, fill: slate))
  content((4.9, 2.5), t("→ wait for the new revision,", size: 4.8pt, fill: slate))
  content((4.9, 2.25), t("for a bounded time", size: 4.8pt, fill: slate))
  // provider
  bx((8.4, 3.0), (11, 4.0), st: "ok")
  content((9.7, 3.5), tb("Provider", size: 5.4pt, fill: navy))
  arr((6.25, 3.65), (8.35, 3.65), c: gold)
  content((7.3, 3.72), anchor: "south", t("one refresh", size: 4.8pt, fill: gold.darken(10%)))
  arr((8.35, 3.3), (6.25, 3.3), c: gold, dash: true)
  content((7.3, 3.23), anchor: "north", t("RT2 + new access", size: 4.8pt, fill: gold.darken(10%)))
  // publication
  bx((3.6, 0.0), (6.2, 0.9), st: "heal")
  content((4.9, 0.62), t("publish: revision 8", size: 5pt, fill: heal))
  content((4.9, 0.33), t("access + refresh together", size: 4.6pt, fill: heal))
  arr((4.9, 1.27), (4.9, 0.95), c: heal)
  content((6.4, 0.45), anchor: "west", ti("waiters see revision 8 and return its token;", size: 4.8pt))
  content((6.4, 0.2), anchor: "west", ti("no waiter ever creates a second dispatch", size: 4.8pt))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 8 — Claims age
// ═════════════════════════════════════════════════════════════

#let fig-claims-age() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let x0 = 0.8
  let W = 10.2
  let X(m) = x0 + m / 50 * W
  // tracks
  content((x0 - 0.1, 3.1), anchor: "east", t("login claims", size: 4.9pt, fill: slate))
  content((x0 - 0.1, 2.25), anchor: "east", t("current claims", size: 4.9pt, fill: slate))
  content((x0 - 0.1, 1.35), anchor: "east", t("permission reads", size: 4.9pt, fill: slate))
  bx((X(0), 2.95), (X(50), 3.25), st: "ghost", r: 0.04)
  content((X(31), 3.1), t("auth_time · acr · amr: fixed at login, never replaced", size: 4.8pt, fill: slate))
  // current-claims segments
  let segs = ((0, 21, "iat 0: roles {admin, staff}", "ok"), (21, 38, "iat 21: roles {staff}", "sup"), (38, 50, "iat 38", "ok"))
  for (a, b, s, st) in segs {
    bx((X(a), 2.1), (X(b), 2.4), st: st, r: 0.04)
    content(((X(a) + X(b)) / 2, 2.25), t(s, size: 4.8pt, fill: S(st).text))
  }
  // bound windows
  for a in (0, 21, 38) {
    rect((X(a), 1.95), (X(calc.min(a + 15, 50)), 2.02), fill: gold, stroke: none)
  }
  content((X(7.5), 1.88), anchor: "north", t("bound: 15 min", size: 4.5pt, fill: gold.darken(10%)))
  // reads
  let reads = ((3, "ok"), (9, "ok"), (14, "ok"), (21, "renew"), (26, "ok"), (33, "ok"), (38, "renew"), (44, "ok"))
  for (m, kind) in reads {
    if kind == "ok" {
      circle((X(m), 1.35), radius: 0.08, fill: heal, stroke: none)
    } else {
      circle((X(m), 1.35), radius: 0.11, fill: navy, stroke: none)
      line((X(m), 1.47), (X(m), 2.05), stroke: 0.6pt + navy, mark: arrow-mark(navy))
    }
  }
  // role removed at provider
  line((X(17), 0.75), (X(17), 3.45), stroke: (paint: crash, thickness: 0.6pt, dash: "dashed"))
  content((X(17), 3.5), anchor: "south", t("admin removed at the provider", size: 4.8pt, fill: crash))
  line((X(17), 0.9), (X(21), 0.9), stroke: 0.5pt + crash, mark: (start: "|", end: "|", fill: crash, scale: 0.4))
  content((X(21) + 0.08, 0.9), anchor: "west", t("lag ≤ bound: the next read past it renews", size: 4.8pt, fill: crash))
  // axis
  line((X(0), 0.45), (X(50), 0.45), stroke: 0.5pt + slate)
  for m in (0, 10, 20, 30, 40, 50) {
    line((X(m), 0.45), (X(m), 0.38), stroke: 0.5pt + slate)
    content((X(m), 0.32), anchor: "north", t(str(m) + " min", size: 4.8pt, fill: slate))
  }
  circle((X(1), -0.25), radius: 0.08, fill: heal, stroke: none)
  content((X(1) + 0.15, -0.25), anchor: "west", t("within the bound: claims returned, no provider call", size: 4.8pt, fill: slate))
  circle((X(26), -0.25), radius: 0.11, fill: navy, stroke: none)
  content((X(26) + 0.17, -0.25), anchor: "west", t("past the bound: one shared refresh, then check again", size: 4.8pt, fill: slate))
})

#let fig-circuit() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  state("closed", (1.3, 1.6), "closed", st: "heal", w: 1.6)
  state("open", (5.6, 1.6), "open · 60 s", st: "crash", w: 1.9)
  state("probe", (9.8, 1.6), "one probe", st: "sup", w: 1.7)
  arr((2.15, 1.8), (4.6, 1.8), c: crash)
  content((3.4, 1.88), anchor: "south", t("a renewal meets a provider fault", size: 4.7pt, fill: crash))
  content((3.4, 2.15), anchor: "south", t("outcome unknown · 429 · claims not renewed", size: 4.7pt, fill: crash))
  arr((6.6, 1.6), (8.9, 1.6), c: slate)
  content((7.75, 1.68), anchor: "south", t("window ends", size: 4.7pt, fill: slate))
  content((7.75, 1.5), anchor: "north", t("next renewal is the probe", size: 4.7pt, fill: slate))
  bezier((9.8, 1.3), (1.3, 1.3), (8, 0.2), (3, 0.2), stroke: 0.6pt + heal, mark: arrow-mark(heal))
  content((5.6, 0.4), anchor: "north", t("the probe gets an answer", size: 4.7pt, fill: heal))
  bezier((9.8, 1.9), (5.6, 1.9), (9.0, 3.0), (6.4, 3.0), stroke: 0.6pt + crash, mark: arrow-mark(crash))
  content((7.7, 2.78), anchor: "south", t("the probe meets a fault, or does not report", size: 4.7pt, fill: crash))
  content((5.6, 1.28), anchor: "north", ti("reads past the bound: RenewalPaused, nothing sent", size: 4.6pt, fill: crash))
  content((5.6, -0.3), ti("held per node; ordinary token access never consults it", size: 4.8pt))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 9 — Resource servers
// ═════════════════════════════════════════════════════════════

#let fig-local-vs-remote() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((2.6, 4.6), tb("Local JWT validation (RFC 9068)", size: 6pt, fill: navy))
  content((8.5, 4.6), tb("Introspection (RFC 7662)", size: 6pt, fill: gold.darken(10%)))
  // local
  bx((0.2, 3.2), (2.2, 3.9), st: "ghost")
  content((1.2, 3.55), t("caller + JWT", size: 5pt, fill: slate))
  bx((3.0, 3.2), (5.0, 3.9), st: "heal")
  content((4.0, 3.62), t("resource server", size: 5pt, fill: heal))
  content((4.0, 3.38), t("cached JWKS", size: 4.6pt, fill: heal))
  arr((2.25, 3.55), (2.95, 3.55), c: heal)
  bx((3.0, 1.9), (5.0, 2.5), st: "sup", dash: true)
  content((4.0, 2.2), t("provider: keys only", size: 4.8pt, fill: ink))
  arr((4.0, 2.55), (4.0, 3.15), c: gold, dash: true)
  content((4.1, 2.85), anchor: "west", ti("rarely", size: 4.6pt))
  // remote
  bx((6.1, 3.2), (8.1, 3.9), st: "ghost")
  content((7.1, 3.55), t("caller + token", size: 5pt, fill: slate))
  bx((8.9, 3.2), (10.9, 3.9), st: "heal")
  content((9.9, 3.62), t("resource server", size: 5pt, fill: heal))
  content((9.9, 3.38), t("with credentials", size: 4.6pt, fill: heal))
  arr((8.15, 3.55), (8.85, 3.55), c: heal)
  bx((8.9, 1.9), (10.9, 2.5), st: "sup")
  content((9.9, 2.2), t("provider: active?", size: 4.8pt, fill: ink))
  arr((9.75, 3.15), (9.75, 2.55), c: gold)
  arr((10.05, 2.55), (10.05, 3.15), c: gold, dash: true)
  content((10.2, 2.85), anchor: "west", ti("every", size: 4.6pt))
  // revocation timelines
  let tl(x0, w, lag, c, label) = {
    line((x0, 1.0), (x0 + w, 1.0), stroke: 0.5pt + slate)
    line((x0 + 1.0, 0.8), (x0 + 1.0, 1.25), stroke: 0.7pt + crash)
    content((x0 + 1.0, 1.3), anchor: "south", t("revoked", size: 4.6pt, fill: crash))
    rect((x0 + 1.0, 0.93), (x0 + 1.0 + lag, 1.07), fill: c, stroke: none)
    content((x0 + 1.0 + lag / 2, 0.85), anchor: "north", t(label, size: 4.6pt, fill: c))
  }
  tl(0.2, 4.8, 3.2, crash, "still accepted until exp")
  tl(6.1, 4.8, 0.12, heal, "")
  content((7.25, 0.75), anchor: "north-west", t("refused at the next request", size: 4.6pt, fill: heal))
  content((2.6, 0.2), ti("no request per token · lag bounded by token lifetime", size: 4.8pt))
  content((8.5, 0.2), ti("fresh state · a round trip and an availability dependency", size: 4.8pt))
  line((5.55, 0), (5.55, 4.8), stroke: (paint: mist.darken(15%), thickness: 0.5pt, dash: "dotted"))
})

// ═════════════════════════════════════════════════════════════
//  CHAPTER 10 — Logout
// ═════════════════════════════════════════════════════════════

#let fig-logout() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  let (b, a, s, p) = (0.9, 4.1, 7.1, 10.2)
  let top = 3.55
  let bottom = 0.15
  lane(b, top, bottom, "Browser", st: "ghost", w: 1.5)
  lane(a, top, bottom, "Application", sub: "Hellhound logout", st: "ok", w: 1.9)
  lane(s, top, bottom, "Custody store", st: "heal", w: 1.7)
  lane(p, top, bottom, "Provider", st: "sup", w: 1.5)
  msg(3.25, b, a, [POST /logout (CSRF-checked)])
  msg(2.85, a, s, [end custody, keep tombstone], c: heal)
  msg(2.45, s, a, [confirmed], c: heal, dash: true)
  msg(2.05, a, p, [RFC 7009 revoke refresh token], c: gold.darken(10%))
  msg(1.65, p, a, [200, or failure: custody stays ended], c: gold.darken(10%), dash: true)
  msg(1.25, a, b, [303 to end-session endpoint], c: navy, dash: true)
  msg(0.85, b, p, [the provider ends its own session], c: slate)
  line((p, 0.45), (a, 0.45), stroke: (paint: mist.darken(25%), thickness: 0.6pt, dash: "dotted"), mark: arrow-mark(mist.darken(25%)))
  content(((a + p) / 2, 0.47), anchor: "south", box(fill: paper, inset: (x: 1.5pt), t("back-channel logout token: not provided by Hellhound", size: 4.8pt, fill: slate, style: "italic")))
})

// Decorative section ornament
#let ornament() = align(center, block(above: 1.4em, below: 1.4em,
  text(fill: gold, size: 9pt, font: serif)[◆ #h(6pt) ◆ #h(6pt) ◆]))

// ═════════════════════════════════════════════════════════════
//  Redrawn conceptual figures
// ═════════════════════════════════════════════════════════════

// The login cookie as a concept: a sealed envelope the browser carries
#let fig-cookie() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  content((0, 4.2), anchor: "west", tb("What the browser holds", size: 5.8pt, fill: navy))
  let parts = (
    (0, 2.2, "__Host-", "crash"),
    (2.25, 6.5, "hellhound_login_ + hash(state)", "ok"),
    (6.55, 11.1, "= sealed pending login", "sup"),
  )
  for (x1, x2, s, st) in parts {
    bx((x1, 3.45), (x2, 3.9), st: st)
    content(((x1 + x2) / 2, 3.675), tm(s, size: 5pt, fill: S(st).text))
  }
  content((1.1, 3.3), anchor: "north", ti("no subdomain can set it", size: 4.6pt))
  content((4.32, 3.3), anchor: "north", ti("one cookie per login: tabs do not collide", size: 4.6pt))
  content((8.82, 3.3), anchor: "north", ti("Secure · HttpOnly · Path=/ · Max-Age = login lifetime", size: 4.6pt))
  // the envelope
  bx((0.6, 0.2), (6.4, 2.6), st: "sup")
  content((3.5, 2.38), tb("AES-256-GCM seal", size: 5.6pt, fill: ink))
  let items = ("state · nonce · PKCE verifier", "redirect URI · scopes · max_age", "issuer · client id", "expiry")
  for (i, it) in items.enumerate() {
    content((3.5, 1.95 - i * 0.33), t(it, size: 5pt, fill: ink))
  }
  content((3.5, 0.45), ti("additional data: the state", size: 4.8pt, fill: gold.darken(15%)))
  // key ring on the server
  bx((7.6, 0.9), (11.0, 2.1), st: "ok")
  content((9.3, 1.7), tb("server keeps only", size: 5.2pt, fill: navy))
  content((9.3, 1.38), t("the sealing key ring", size: 5pt, fill: navy))
  content((9.3, 1.12), ti("same key on every node", size: 4.6pt, fill: navy))
  arr((7.55, 1.5), (6.45, 1.5), c: navy, both: true)
  content((7.0, 1.6), anchor: "south", t("seal · open", size: 4.6pt, fill: navy))
  content((9.3, 0.55), anchor: "north", ti("a cookie moved to another state's", size: 4.6pt))
  content((9.3, 0.32), anchor: "north", ti("name, key or client does not open", size: 4.6pt))
})

#let fig-custody() = cetz.canvas(length: 1cm, {
  import cetz.draw: *
  bx((0, 2.6), (3.1, 3.7), st: "ghost")
  content((1.55, 3.45), tb("Application session", size: 5.4pt, fill: slate))
  content((1.55, 3.17), t("its own cookie, its own rules", size: 4.8pt, fill: slate))
  bx((0.25, 2.72), (2.85, 3.0), st: "sup", r: 0.03)
  content((1.55, 2.86), tm("random reference", size: 4.6pt))
  arr((3.15, 3.15), (4.05, 3.15), c: navy)
  bx((4.1, 2.6), (7.1, 3.7), st: "ok")
  content((5.6, 3.45), tb("Hellhound custody", size: 5.4pt, fill: navy))
  content((5.6, 3.17), t("key = hash(reference)", size: 4.8pt, fill: navy))
  content((5.6, 2.9), t("seals and opens records", size: 4.8pt, fill: navy))
  arr((7.15, 3.15), (8.05, 3.15), c: gold)
  content((7.6, 3.05), anchor: "north", t("CAS", size: 4.6pt, fill: gold.darken(10%)))
  bx((8.1, 2.6), (11.1, 3.7), st: "sup")
  content((9.6, 3.45), tb("Any database", size: 5.4pt, fill: ink))
  content((9.6, 3.17), t("key · version · expiry", size: 4.8pt, fill: ink))
  content((9.6, 2.9), t("opaque sealed bytes", size: 4.8pt, fill: ink))
  bx((4.1, 0.0), (11.1, 2.05), st: "heal")
  content((7.6, 1.82), tb("Inside the seal", size: 5.4pt, fill: heal))
  let items = (
    ("identity", "issuer + subject, the login claims"),
    ("tokens", "access · refresh · latest ID token"),
    ("revision", "which token generation is current"),
    ("lifetime", "idle and absolute deadlines"),
  )
  for (i, (k, v)) in items.enumerate() {
    content((4.35, 1.45 - i * 0.33), anchor: "west", tb(k, size: 4.9pt, fill: heal))
    content((5.45, 1.45 - i * 0.33), anchor: "west", t(v, size: 4.9pt, fill: ink))
  }
  line((9.6, 2.55), (9.6, 2.1), stroke: (paint: heal, thickness: 0.5pt, dash: "dotted"))
  content((0, 1.5), anchor: "west", ti("a database reader sees", size: 4.8pt))
  content((0, 1.25), anchor: "west", ti("no token and no reference;", size: 4.8pt))
  content((0, 1.0), anchor: "west", ti("a writer cannot forge or", size: 4.8pt))
  content((0, 0.75), anchor: "west", ti("swap rows, but can restore", size: 4.8pt))
  content((0, 0.5), anchor: "west", ti("an older copy whole", size: 4.8pt, fill: crash))
})
