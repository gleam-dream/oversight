#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "Keeping the Gate: OpenID Connect, OAuth Tokens and Custody with Hellhound",
  short-title: "Keeping the Gate")

// Works are cited by key; numbers follow the order of `works` below.
#let works = (
  ("rfc6749", "The OAuth 2.0 Authorization Framework (RFC 6749)", "IETF", "https://www.rfc-editor.org/rfc/rfc6749"),
  ("rfc6750", "The OAuth 2.0 Authorization Framework: Bearer Token Usage (RFC 6750)", "IETF", "https://www.rfc-editor.org/rfc/rfc6750"),
  ("rfc5849", "The OAuth 1.0 Protocol (RFC 5849)", "IETF", "https://www.rfc-editor.org/rfc/rfc5849"),
  ("core", "OpenID Connect Core 1.0 incorporating errata set 2", "OpenID Foundation", "https://openid.net/specs/openid-connect-core-1_0.html"),
  ("disc", "OpenID Connect Discovery 1.0 incorporating errata set 2", "OpenID Foundation", "https://openid.net/specs/openid-connect-discovery-1_0.html"),
  ("rfc7636", "Proof Key for Code Exchange by OAuth Public Clients (RFC 7636)", "IETF", "https://www.rfc-editor.org/rfc/rfc7636"),
  ("rfc9700", "Best Current Practice for OAuth 2.0 Security (RFC 9700)", "IETF", "https://www.rfc-editor.org/rfc/rfc9700"),
  ("oauth21", "The OAuth 2.1 Authorization Framework (draft-ietf-oauth-v2-1-17)", "IETF Datatracker", "https://datatracker.ietf.org/doc/draft-ietf-oauth-v2-1/"),
  ("rfc10017", "OAuth 2.0 for Browser-Based Applications (RFC 10017)", "IETF", "https://www.rfc-editor.org/info/rfc10017"),
  ("rfc7519", "JSON Web Token (RFC 7519)", "IETF", "https://www.rfc-editor.org/rfc/rfc7519"),
  ("rfc7515", "JSON Web Signature (RFC 7515)", "IETF", "https://www.rfc-editor.org/rfc/rfc7515"),
  ("rfc7517", "JSON Web Key (RFC 7517)", "IETF", "https://www.rfc-editor.org/rfc/rfc7517"),
  ("rfc9068", "JSON Web Token (JWT) Profile for OAuth 2.0 Access Tokens (RFC 9068)", "IETF", "https://www.rfc-editor.org/rfc/rfc9068"),
  ("mclean", "Critical vulnerabilities in JSON Web Token libraries", "Tim McLean, Auth0 blog", "https://auth0.com/blog/critical-vulnerabilities-in-json-web-token-libraries/"),
  ("rfc8725", "JSON Web Token Best Current Practices (RFC 8725)", "IETF", "https://www.rfc-editor.org/rfc/rfc8725"),
  ("gooidc", "jwks.go: RemoteKeySet (go-oidc v3)", "coreos/go-oidc on GitHub", "https://github.com/coreos/go-oidc/blob/v3/oidc/jwks.go"),
  ("rfc9207", "OAuth 2.0 Authorization Server Issuer Identification (RFC 9207)", "IETF", "https://www.rfc-editor.org/rfc/rfc9207"),
  ("fett", "A Comprehensive Formal Security Analysis of OAuth 2.0", "Fett, Küsters, Schmitz · CCS 2016", "https://arxiv.org/abs/1601.01229"),
  ("spring", "OAuth 2.0 Client: Authorization Grant Support", "Spring Security Reference", "https://docs.spring.io/spring-security/reference/servlet/oauth2/client/authorization-grants.html"),
  ("openidclient", "openid-client README", "panva/openid-client on GitHub", "https://github.com/panva/openid-client"),
  ("authjs", "checks.ts: PKCE, state and nonce cookies", "nextauthjs/next-auth on GitHub", "https://github.com/nextauthjs/next-auth/blob/main/packages/core/src/lib/actions/callback/oauth/checks.ts"),
  ("cookies", "Cookies: HTTP State Management Mechanism (draft-ietf-httpbis-rfc6265bis-22)", "IETF Datatracker", "https://datatracker.ietf.org/doc/draft-ietf-httpbis-rfc6265bis/"),
  ("nist", "Recommendation for Block Cipher Modes of Operation: GCM and GMAC (SP 800-38D)", "NIST", "https://nvlpubs.nist.gov/nistpubs/Legacy/SP/nistspecialpublication800-38d.pdf"),
  ("xoauth2", "oauth2.go: ReuseTokenSource (golang.org/x/oauth2)", "golang/oauth2 on GitHub", "https://github.com/golang/oauth2/blob/master/oauth2.go"),
  ("auth0", "Refresh Token Rotation", "Auth0 documentation", "https://auth0.com/docs/secure/tokens/refresh-tokens/refresh-token-rotation"),
  ("auth0cfg", "Configure Refresh Token Rotation", "Auth0 documentation", "https://auth0.com/docs/secure/tokens/refresh-tokens/configure-refresh-token-rotation"),
  ("rfc9449", "OAuth 2.0 Demonstrating Proof of Possession (DPoP) (RFC 9449)", "IETF", "https://www.rfc-editor.org/rfc/rfc9449"),
  ("rfc7662", "OAuth 2.0 Token Introspection (RFC 7662)", "IETF", "https://www.rfc-editor.org/rfc/rfc7662"),
  ("rfc7009", "OAuth 2.0 Token Revocation (RFC 7009)", "IETF", "https://www.rfc-editor.org/rfc/rfc7009"),
  ("rplogout", "OpenID Connect RP-Initiated Logout 1.0", "OpenID Foundation", "https://openid.net/specs/openid-connect-rpinitiated-1_0.html"),
  ("bclogout", "OpenID Connect Back-Channel Logout 1.0", "OpenID Foundation", "https://openid.net/specs/openid-connect-backchannel-1_0.html"),
  ("oidcc", "oidcc: OpenID Connect client library for Erlang", "erlef/oidcc on GitHub", "https://github.com/erlef/oidcc"),
  ("readme", "Hellhound README", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/README.md"),
  ("design", "Hellhound design layer", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/design/design.typ"),
  ("cookieadr", "Pending logins live in sealed browser cookies (decision record)", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/adr/0026-pending-logins-live-in-sealed-browser-cookies.md"),
  ("refreshadr", "Refresh custody preserves uncertain effects (decision record)", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/adr/0005-refresh-uncertainty.md"),
  ("claimsadr", "Sessions read current claims, and one read bounds their age (decision record)", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/adr/0025-current-claims-and-a-bounded-claims-read.md"),
  ("custodyadr", "A sealed compare-and-set port preserves custody authority (decision record)", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/adr/0004-sealed-cas-custody.md"),
  ("profileadr", "Access tokens are validated under a named issuer profile (decision record)", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/docs/adr/0027-access-token-profiles.md"),
  ("src", "src/hellhound.gleam", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/src/hellhound.gleam"),
  ("config", "src/hellhound/config.gleam", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/src/hellhound/config.gleam"),
  ("resource", "src/hellhound/resource.gleam", "gleam-dream/hellhound", "https://github.com/gleam-dream/hellhound/blob/main/src/hellhound/resource.gleam"),
)
#let cite(..keys) = src(..keys.pos().map(k => {
  let i = works.position(w => w.at(0) == k)
  assert(i != none, message: "unknown work " + k)
  i + 1
}))
#let A0 = text(number-type: "lining")[Auth0]

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 24mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · OpenID Connect", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[Keeping\ the Gate]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      OpenID Connect, OAuth tokens and the\ custody of identity, through Hellhound]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("Login · Tokens · Custody · Refresh · Validation · Logout", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on delegated identity", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[Keeping the Gate]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Authentication, authorization and the tokens\ between them]
    #v(10mm)
    #box(width: 62mm, mini-token())
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam, checked against Hellhound 0.5.0. Hellhound is pre-production and not certified.])
]

// ═════════════════════════════════════════════════════════════
//  CONTENTS
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt)
  #v(6mm)
  #label-text("Contents", fill: gold, size: 6.8pt, tracking: 0.32em)
  #v(3mm)
  #line(length: 16mm, stroke: 1.2pt + gold)
  #v(4mm)
  #outline(title: none, depth: 1)
]

#pagebreak()
#counter(page).update(1)

// ═════════════════════════════════════════════════════════════
= Who Is Asking, and How Tokens Answer
// ═════════════════════════════════════════════════════════════

#opening[Every protected request poses two questions. Who is asking is authentication: establishing an identity. What that identity may do is authorization: a decision about permission. One login screen seems to answer both, so they are often run together, yet they have different owners and different lifetimes. OAuth 2.0 was written to delegate access, OpenID Connect was layered on it to establish identity, and much of what goes wrong in practice comes from treating the evidence of one as the answer to the other.]

== From Shared Passwords to Delegated Grants

Before OAuth, a service that wanted a user's data at another service asked for the user's password there. The OAuth 1.0 specification of April 2010 opens with that case: a printing service that needs a user's photos, to be reached "without sharing her username and password"#cite("rfc5849"). OAuth 2.0 replaced it in October 2012 as RFC 6749, with RFC 6750 for bearer tokens#cite("rfc6749", "rfc6750"). Its central idea is the *grant*: the user authorizes a client at a trusted server, and the client receives a token scoped to particular access and limited in time, instead of a password. RFC 6749 names four roles: resource owner, resource server, client and authorization server#cite("rfc6749").

#fig(fig-roles(), caption: [The four OAuth roles and their OpenID Connect names. The person signs in only at the authorization server; the client receives tokens over a back channel and presents an access token to the resource server. Hellhound plays the client and resource-server roles, never the authorization server.])

OAuth 2.0 says nothing about who the user is: an access token tells an API that some client may act, not that a person is present. OpenID Connect Core 1.0 added the missing piece, the *ID token*: a signed statement from the provider, now called the OpenID provider, about an authentication event, addressed to the client, now called the relying party#cite("core").

#keyidea[An ID token is evidence of authentication, addressed to the client. An access token is a credential for an API, addressed to the resource server. Neither is a permission decision.]

== Where the Standards Stand

OAuth 2.0 left choices that later proved unsafe, and the working group has narrowed them. RFC 9700, the security Best Current Practice of January 2025, says clients should not use the implicit grant, that the password grant "MUST NOT be used", that public clients must use PKCE, and that redirect URIs must be matched exactly#cite("rfc9700"). The OAuth 2.1 draft, still an Internet-Draft, folds those rules into the core and keeps only the authorization code, client credentials and refresh token grants#cite("oauth21").

For web applications the deployment pattern has settled too. RFC 10017 (August 2026) ranks browser architectures by security and puts first the *backend for frontend*: a server-side confidential client holds the tokens, and the browser holds only a `Secure`, `HttpOnly` session cookie#cite("rfc10017"). A typical deployment therefore has four parts: an identity provider such as Keycloak, Okta or Entra ID; a web backend that signs people in and keeps their tokens; one or more APIs that validate access tokens; and the browser, which never sees a token.

== Where Hellhound Sits

Hellhound is a Gleam library for Erlang/OTP that plays the server-side parts of that picture. As a *relying party* it signs browser users in and keeps their tokens; as a *service client* it obtains its own tokens with client credentials; as a *resource server* it validates access tokens#cite("readme", "design"). It is version 0.5.0 and pre-production#cite("readme"). It supplies no authorization server, no browser session and no permission policy: the application decodes checked claims into its own types and decides what they permit#cite("design").

Its neighbours divide the same work differently. On the BEAM, oidcc is the Erlang Ecosystem Foundation's certified OpenID Connect client, with a supervised provider-configuration worker and automatic key refresh#cite("oidcc"). On the JVM, Spring Security's client keeps the pending login in the servlet session#cite("spring"). In Node, openid-client provides protocol functions and leaves storage to the application#cite("openidclient"). In Go, `golang.org/x/oauth2` refreshes tokens on demand and `go-oidc` verifies ID tokens#cite("xoauth2", "gooidc"). Hellhound is closer to the toolkits than to the frameworks, with three exceptions that the later chapters explain: it owns where a pending login lives, it owns token custody and refresh, and it reports an outcome that may have reached the provider as exactly that.

== Tokens and the Keys Behind Them

A token that crosses a trust boundary must carry its own proof. OpenID Connect and the JWT access-token profile use the JOSE standards for that proof: a JSON Web Token is a set of claims, a JSON Web Signature binds the claims to a key, and a JSON Web Key publishes the key. The format is easy to read by eye. Its failures have come from implementations that let the token say how it should be checked.

=== Anatomy of a Signed Token

RFC 7519 (May 2015) defines the JWT and seven registered claims: `iss`, `sub`, `aud`, `exp`, `nbf`, `iat` and `jti`, with times in seconds since the epoch#cite("rfc7519"). RFC 7515 defines the signature; its compact form is three base64url segments, header, payload and signature, where the signature covers the first two as they appear#cite("rfc7515"). The header's `alg` is required and its `kid` is only "a hint indicating which key was used"#cite("rfc7515"). RFC 7517 publishes keys as a JWK Set, in which `kid` lets a verifier "choose among a set of keys … during key rollover"#cite("rfc7517").

#fig(fig-jws(), caption: [A signed ID token, decoded from its three base64url segments. The signature covers the encoded header and payload, so changing either breaks it; the `kid` only says which published key to try.])

The same form carries two tokens that must not be confused. An ID token is addressed to the client by its `client_id` and is read only by the client#cite("core"). A JWT access token under RFC 9068 (October 2021) is addressed to an API, carries `typ: at+jwt`, and is read only by the resource server; the explicit type exists so that an ID token from the same issuer cannot be presented to an API as an access token#cite("rfc9068"). Not every issuer sets that type; the last chapter shows how a resource server then tells the two tokens apart.

=== Who Chooses the Algorithm

In 2015 Tim McLean described two flaws common to JWT libraries: some accepted `alg: none` as a valid signature, and some, given an RSA public key and a token whose header said `HS256`, used the public key as an HMAC secret, which anyone can do#cite("mclean"). RFC 8725 answers both with one rule: libraries "MUST enable the caller to specify a supported set of algorithms" and use no other#cite("rfc8725"). Hellhound takes the rule a step further: its algorithm type has no variant for `none` or for HMAC, so neither can be configured, and the allowlist is checked before any key is selected#cite("config", "design").

#antipattern(
  [Verifying a JWT with a call that reads the algorithm from the token header and passes whatever key the application holds for that issuer.],
  [The token's author chooses how it is checked. An unsigned token or an RSA key used as an HMAC secret turns verification into a formality#cite("mclean", "rfc8725").],
  [Configure the accepted algorithms, check the header against them before any key lookup, and select only keys whose type fits the algorithm.],
)

=== Keys That Rotate

A provider publishes its keys at the `jwks_uri` named in its discovery document#cite("disc"), and rotates them. A relying party learns of a new key only when a token signed with it arrives, so the usual rule is to fetch the key set again when a token names an unknown `kid`. That rule has an amplification problem: the `kid` is read before the signature is checked, so an attacker can send a stream of random identifiers and turn each request into a request to the provider. go-oidc, for example, refetches on every cache miss, sharing one in-flight fetch among concurrent callers but with no minimum interval#cite("gooidc").

Hellhound bounds the refetch by time alone: one key cache starts at most one unknown-key fetch per 30-second window, however many distinct identifiers arrive, and refuses the rest without a request#cite("design"). The price is stated in its design: a genuine rotation that arrives during an attack can be refused for up to one window. A second rule protects the cache itself. When the cache process restarts, the replacement starts empty and discovers afresh, and a fetch begun by its predecessor can never deliver an old key set to it; otherwise a key the provider had removed could be accepted again#cite("design").

// ═════════════════════════════════════════════════════════════
= The Code Flow and Its Guards
// ═════════════════════════════════════════════════════════════

#opening[The authorization code flow is the one grant that current guidance keeps for signing people in. It is a detour: the client sends the browser to the provider, the provider sends it back with a short-lived code, and the client exchanges the code for tokens over a direct connection. Each leg through the browser has an attack aimed at it, and each parameter of the flow is the answer to one.]

== The Flow

RFC 6749 §4.1 defines it#cite("rfc6749"). The client redirects the browser to the authorization endpoint with its `client_id`, a registered `redirect_uri`, the scopes and a `state`; the provider authenticates the person and redirects back with a `code` and the same `state`; the client posts the code to the token endpoint. The code must expire shortly, with a maximum lifetime of ten minutes recommended, may be used only once, and a second use should make the provider revoke the tokens it already issued for it#cite("rfc6749"). OpenID Connect adds `scope=openid`, a `nonce` and the ID token#cite("core").

#fig(fig-code-flow(), caption: [The code flow with PKCE and OpenID Connect, as a Hellhound relying party runs it. Steps 1 to 5 pass through the browser and can be observed or forged there; steps 6 and 7 are a direct, authenticated exchange with the provider.])

== PKCE

RFC 7636, Proof Key for Code Exchange (September 2015), was written for a malicious app that registers the same URI scheme as a legitimate one and receives its code#cite("rfc7636"). Before redirecting, the client makes a random `code_verifier`, recommended as 32 random bytes in base64url, and sends only its hash, `BASE64URL(SHA256(verifier))`, as the `code_challenge`. At the token endpoint it presents the verifier and the provider checks the hash#cite("rfc7636"). RFC 9700 extended PKCE to every client because it also stops *code injection*, an attacker pushing a stolen code into their own session#cite("rfc9700").

#fig(fig-pkce(), caption: [PKCE. Only the hash of the verifier travels through the browser, so a party that intercepts the code still cannot redeem it.])

== State, Nonce and Issuer

The remaining parameters each bind one message to one context.

- *State* binds the callback to the browser that started the login. Without it an attacker can complete their own login in the victim's browser, so the victim works inside the attacker's account: login CSRF. RFC 6749 requires the client to bind `state` to the browser's session#cite("rfc6749").
- *Nonce* binds the ID token to the request. OIDC Core uses it "to mitigate replay attacks": an ID token captured from one login cannot be replayed into another#cite("core").
- *Issuer* binds the response to the provider. A client that trusts several providers can be tricked by a malicious one into handing it a code issued by an honest one, the mix-up attack. RFC 9207 (March 2022) adds `iss` to the authorization response, and the client must reject a mismatch#cite("rfc9207"). Formal analysis of OAuth 2.0 by Fett, Küsters and Schmitz found four attacks of this kind that broke it as then specified#cite("fett").

#figure(kind: table, supplement: "Table", placement: auto, caption: [Attacks on the code flow and the binding that stops each#cite("rfc9700", "rfc9207").],
  table(
    columns: (24%, 1fr, 25%),
    table.header([Attack], [What the attacker does], [Defence]),
    [Login CSRF], [plants their own login in the victim's browser], [`state` bound to the browser],
    [Code interception], [receives the code at a lookalike redirect], [PKCE (S256)],
    [Code injection], [inserts a stolen code into their own callback], [PKCE, nonce],
    [ID-token replay], [reuses an ID token from another login], [`nonce`],
    [Mix-up], [routes one provider's code to another], [`iss` (RFC 9207)],
    [Redirect manipulation], [registers a near-match redirect URI], [exact string matching],
  ))

Hellhound sends `state`, a PKCE challenge and `nonce` on every login and requires S256. It checks an `iss` the provider returns whenever one is present, and requires it when the provider advertises support or the application configures it to; by default a provider that does not advertise support may omit it#cite("config", "design"). A login may choose its redirect URI only from a list fixed at configuration, compared by exact string equality#cite("design"). In production that exactness has a practical edge: a reverse proxy in front of the application must preserve the public scheme, host and path, or the callback address no longer matches the registered one#cite("design").

#keyidea[Each parameter binds one thing: `state` the callback to a browser, PKCE the code to its requester, `nonce` the ID token to the request, `iss` the response to a provider. Remove one and its attack returns.]

// ═════════════════════════════════════════════════════════════
= Where a Pending Login Lives
// ═════════════════════════════════════════════════════════════

#opening[Between the redirect and the callback a login is pending, and its state, nonce, PKCE verifier and redirect URI have to be kept somewhere. Most libraries keep them on the server. That choice has a cost that appears only under attack, because the login start is the one endpoint an anonymous visitor can call as often as they like. Hellhound keeps each pending login in the browser that started it, sealed so the server can trust it on return. This is the first of its distinctive ideas.]

== Three Places to Keep It

The conventional place is the server session: Spring Security stores the authorization request in the `HttpSession` until the callback#cite("spring"), and openid-client tells applications to store the verifier and state "in the end-user session"#cite("openidclient"). Auth.js keeps them in the browser instead, as three encrypted cookies with a fifteen-minute lifetime, cleared at the callback#cite("authjs"). Hellhound's earlier versions kept a server-side store of pending logins.

That store is where the problem showed. Each login start occupied a record for twice the ten-minute login lifetime, so about 84 anonymous requests a second kept a 100 000-record store full, and from then on every user's login was refused#cite("cookieadr"). The obvious repairs fail for a common reason. A cap per browser does not help, because an attacker presents a new browser identity on every request; any shared capacity an anonymous caller can consume, an attacker can fill#cite("cookieadr"). The fix was to remove the shared state.

#fig(fig-store-vs-cookie(), caption: [A shared store is capacity an anonymous caller can consume. A per-browser sealed cookie gives each pending login its own storage, paid for by the browser that asked for it.])

== The Sealed Login Cookie

`begin_login` now writes nothing on the server. It seals the pending login, state, nonce, verifier, redirect URI, issuer, client id and expiry, with AES-256-GCM under the client's key ring, and returns it as a cookie with the redirect#cite("cookieadr", "readme"). Each part of the cookie does one job.

#fig(fig-cookie(), caption: [The login cookie as a concept: a sealed envelope that only the starting browser carries. Its name ties it to one login; its prefix ties it to the host; the seal makes it unreadable and unforgeable by the browser.])

- *The `__Host-` prefix.* Under the cookie draft, a browser accepts a `__Host-` cookie only with `Secure`, `Path=/` and no `Domain`, from a secure origin#cite("cookies"). A sibling subdomain therefore cannot plant a pending login of its own, which closes the login-CSRF route that a looser cookie would leave open#cite("cookieadr").
- *A name per login.* The name ends in a digest of the state, so logins started in several tabs keep separate cookies and each completes#cite("cookieadr").
- *The seal.* GCM is authenticated encryption: the browser can neither read nor alter the contents. Its *additional data*, authenticated but not encrypted, binds the seal to the state, so a cookie copied under another login's name does not open. Issuer and client id inside the seal stop one client from completing a login started by another that shares its key#cite("cookieadr").
- *`SameSite` and lifetime.* `Lax` lets the cookie return on the provider's top-level redirect; it lives for the login lifetime and the callback clears it#cite("cookieadr").

To an application the whole mechanism is one call on each side of the redirect. The callback hands the request to `complete_login`, and answers through `callback_response`, which clears the cookie whatever the outcome#cite("readme"):

#block(breakable: false, codefile("callback handler, from the reference consumer")[
```gleam
case hellhound.complete_login(client, req) {
  Ok(session) -> signed_in(hellhound.session_reference(session))
  Error(error) -> failed(hellhound.login_error_action(error))
}
|> hellhound.callback_response(client, req)
```
])

== What a Cookie Cannot Do

A server-side record can be consumed: the first callback marks it used and the second is refused. A sealed cookie cannot, because the server keeps nothing to mark; authenticated encryption proves who made a value, not how often it has been shown. Hellhound gives single use to the party that already enforces it. The provider must accept a code once, and the exchange needs the PKCE verifier, which exists only in that browser's cookie#cite("cookieadr", "rfc6749"). A reload after the callback finds no cookie and is refused locally; two concurrent copies of one callback both reach the provider, which accepts at most one.

The deployment consequence is about keys, not storage. Every node that may receive a callback needs the same sealing key; without a configured key each node seals with a random one, and a callback must return to the node that started the login#cite("readme").

#keyidea(title: "The idea")[Give every pending login its own storage, held by the browser that asked for it, sealed so the server can trust it on return. Login starts then hold no server capacity, and a flood of them cannot refuse anyone else's login.]

// ═════════════════════════════════════════════════════════════
= Holding and Refreshing Tokens
// ═════════════════════════════════════════════════════════════

#opening[After login the relying party holds an access token, usually a refresh token and an ID token, for a person who is no longer looking. These are bearer credentials: RFC 6750 defines a bearer as “any party in possession of the token”#cite("rfc6750"). Where they are kept, who can read them and who may change them is the question of custody; how they are renewed without ever sending a used refresh token twice is the question of refresh.]

== A Reference, Not a Token

Hellhound keeps tokens on the server and gives the application a *session reference*, a random value it stores in its own protected session. The reference names a custody record; it is neither a token nor a permission#cite("design"). The record is stored under a hash of the reference and sealed, so a database reader sees no token and no reference, and a database writer cannot forge a session or swap two sessions' rows#cite("custodyadr").

#fig(fig-custody(), caption: [Three layers of custody. The application keeps a random reference; Hellhound stores the record under its hash, sealed; the database sees a key, a version, an expiry and opaque bytes.])

The seal has limits worth knowing in operation. It cannot stop a whole older row being restored from a backup, so rollback protection stays with whoever controls the database#cite("custodyadr"). Sealing keys must be rotated, through a ring of a current key and retired ones, well before about $2^32$ seals per key, the bound NIST sets for GCM with random nonces#cite("design", "nist").

== Compare-and-Set as the Storage Contract

Custody changes: refresh replaces tokens, use moves the idle deadline, logout ends the session. On several nodes those changes race. Hellhound asks a database for one primitive that any of them can provide: a versioned *compare-and-set*. A write names the version it read, and the store applies it only if the row still has that version; otherwise it reports a conflict and changes nothing#cite("custodyadr"). Every protocol transition is built from that primitive, so an application implements three small operations on PostgreSQL or anything else, and the OAuth state machine stays in one place#cite("custodyadr").

The store must also be honest about what it does not know. "Did not write", "refused" and "may have written" are three distinct answers, because a timeout cannot prove a write did not happen#cite("design").

#antipattern(
  [Copying the provider's access or refresh token into the application's own session cookie, a URL, a log line or an error page because it is convenient to have at hand.],
  [The token is a bearer credential#cite("rfc6750"). Each copy is another place to steal it from, and a copy outside custody is never rotated, revoked or ended with the session.],
  [Keep only the reference in the application session, and take a token from custody when a resource call needs one.],
)

== Refresh Under Uncertainty

Access tokens are short-lived so that a stolen one is useful only briefly; refresh tokens let short access tokens coexist with long sessions. Rotation, a new refresh token on every refresh with the old one invalidated, makes a stolen refresh token detectable. It also makes refresh a one-shot operation, and one-shot operations over a network share a problem: when the answer is lost, the client cannot tell whether the shot was fired. Hellhound's handling of that problem is its second distinctive idea.

=== Rotation and Reuse Detection

RFC 6749 lets a provider issue a new refresh token on each refresh, after which the client must discard the old one#cite("rfc6749"). RFC 9700 turns that into a defence: under rotation the old token is invalidated, and if it is ever presented again the server cannot tell the thief from the owner, so it revokes the active token and forces a new login#cite("rfc9700"). #A0 implements this as reuse detection that invalidates the whole token family#cite("auth0"). The alternative defence is to bind tokens to a key the client holds, as DPoP does#cite("rfc9449").

=== The Lost Response

Suppose the refresh request reaches the provider, which rotates the token, and the response is then lost to a timeout. The client still holds the old token. If it retries, it presents a token the provider has just invalidated, reuse detection fires, and the family is revoked, including the new token the client never received. A network fault has become a sign-out. Providers see this happen; #A0 offers an optional overlap window "to account for potential network concurrency issues"#cite("auth0cfg"). A generic client does not distinguish the cases: Go's `ReuseTokenSource` fetches under a mutex and, after a failure, simply lets the next caller try again#cite("xoauth2").

#fig(fig-lost-response(), caption: [One lost response, two policies. Retrying spends rotation's reuse detection against the legitimate client. Hellhound records that the request may have been sent and never sends that refresh token again.])

Hellhound starts from the transport. Every failed provider request carries *send evidence*: proven not sent, or may have been sent, the second covering any timeout or connection failure after the request left#cite("src"). Its design principle is to preserve uncertainty until something with authority resolves it, so refusal, proven non-action, possible effect and confirmed result stay different outcomes#cite("design").

#pullquote[A timeout after the request left is not a failure to send. It is an unknown, and a rotating token must never be sent twice on an unknown.]

=== A Generation's Permission to Dispatch

Each generation of tokens in custody has a small state machine that decides whether its refresh token may be sent#cite("refreshadr", "design").

#fig(fig-refresh-states(), caption: [Permission to refresh one token generation. A reservation in custody authorizes exactly one provider call. Proof that nothing was processed releases it; a possible send or an unacceptable answer quarantines it; an expired lease orphans it, and only its own late result can settle it.])

The algorithm combines two familiar ideas. The first is a *reservation*: a caller may send the refresh token only after winning a compare-and-set write that marks the generation outstanding. The second is a *lease*: the reservation expires after a bounded time, but unlike an ordinary lock, expiry does not free the generation for another attempt, because the provider may already have rotated the token. An expired reservation is *orphaned*, and only its own late result can settle it#cite("refreshadr"). Possible sending *quarantines* the generation, and the person signs in again on purpose rather than by accident#cite("design"). An HTTP 429, which proves the provider refused before processing the grant, releases the generation#cite("claimsadr").

=== One Refresh Across Many Nodes

When an access token nears expiry, many requests for one session notice at once, possibly on different nodes. Hellhound makes them take turns through custody, so the rule holds across nodes: one request wins the reservation and refreshes, and the others wait for the new revision and use its token#cite("design").

#fig(fig-single-flight(), caption: [Concurrent refreshes of one session. One request wins the conditional write and calls the provider; the rest see a conflict and wait for the published revision, and none of them can create a second call.])

For an application all of this sits behind one call. A handler restores the session from its reference and asks for a usable token; refresh, waiting and quarantine happen inside `access_token`#cite("readme"):

#block(breakable: false, codefile("calling an API, from the reference consumer")[
```gleam
use session <-
  result.try(hellhound.restore_session(client, reference))
use access <-
  result.map(hellhound.access_token(client, session))
hellhound.authorize(api_request, access.token)
```
])

On failure the handler maps the error to one of five closed actions instead of judging retryability itself; a quarantined generation always maps to reauthentication#cite("src").

// ═════════════════════════════════════════════════════════════
= Claims That Age
// ═════════════════════════════════════════════════════════════

#opening[An ID token describes a person at the moment it was issued; a session can last hours longer. If an application reads roles from the login's claims, a role removed at the provider keeps working until the next login. Hellhound's third idea is a read that bounds how old the claims behind a permission check may be, and renews them through refresh when they are older.]

== Login Claims and Current Claims

OIDC Core allows a refresh response to carry a new ID token. When it does, issuer, subject and audience must stay the same, `iat` is the new issue time, and `auth_time` still names the original authentication#cite("core"). A refreshed ID token is therefore fresh evidence about the same login.

Hellhound keeps two claim sets per session. The *login claims* come from the login's ID token and are never replaced; they are the only source of the authentication time and method. The *current claims* come from the latest verified ID token and replace the previous ones whole#cite("claimsadr"). Whole replacement matters: a claim missing from the new token is gone, and a missing roles claim means no roles. Merging new claims into old ones would keep a removed role alive whenever a provider omitted the claim#cite("claimsadr").

== A Bounded Read

A permission check reads claims through `current_identity` with a bound the application chooses per route. Within the bound the claims come back with no provider call; past it, the read refreshes once, shared by all concurrent readers, and checks again#cite("claimsadr"). The result has its own type, `Current`, which only that read can produce, so a permission helper written to take a `Current` cannot be given claims whose age nobody checked. In the reference consumer, `has_role` takes a `Current` and `denied` maps the error's action to a decision#cite("readme"):

#block(breakable: false, codefile("a permission check, from the reference consumer")[
```gleam
case hellhound.current_identity(client, session, claims_age) {
  Ok(current) ->
    case has_role(current, role) {
      True -> Allowed
      False -> Denied
    }
  Error(error) -> denied(client, session, error)
}
```
])

#fig(fig-claims-age(), caption: [Claims age over one session. Login claims never change; each refresh that returns an ID token replaces the current claims. A role removed at the provider stops working within one bound, provided the provider evaluates claims again on refresh.])

The bound limits the age of the last issued token, not the freshness of the provider's own data. Whether a removed role disappears depends on the provider re-evaluating claims on refresh, which a deployment must verify for its own provider#cite("readme"). A provider that never returns an ID token on refresh cannot satisfy any bound; the read reports that as a configuration problem for an operator, not as a reason to sign the person in again, because a new login would end the same way#cite("claimsadr").

== Load and a Circuit Breaker

A bound turns permission checks into refresh traffic: with a 15-minute bound, each continuously active session can refresh up to 96 times a day, where before it refreshed about once per access-token lifetime#cite("claimsadr"). That load needs a brake. Hellhound uses a *circuit breaker*, the pattern familiar from service clients, scoped to this read: when a renewal meets a provider fault, an unknown outcome, a 429 or claims that still fail the bound, the node starts no further renewals from the read for 60 seconds, then lets one probe through#cite("claimsadr").

#fig(fig-circuit(), caption: [The renewal circuit. It pauses only renewals started by the bounded read, on one node; a fault on one session's response does not open it, because one bad session says nothing about the provider.])

Its scope is deliberately narrow. Ordinary token access never consults it, so a handler that reads no roles is never refused a valid token because the provider is struggling with renewals#cite("claimsadr").

#keyidea(title: "A checked age, not a permission")[`current_identity` bounds how old the evidence is. It reads no role and grants nothing; the application still decides what the claims permit.]

// ═════════════════════════════════════════════════════════════
= Validating Tokens and Ending Sessions
// ═════════════════════════════════════════════════════════════

#opening[Two operations remain at the edges of the flow. A resource server sees only a string in an `Authorization` header and must decide whether it is good. A logout has to end sessions held by several parties that each keep their own state. Both are well standardized, and both trade freshness against availability.]

== Local Validation or Introspection

RFC 6750 sends a bearer token in the `Authorization` header and gives a resource server three answers to a bad one: `invalid_request` (400), `invalid_token` (401) and `insufficient_scope` (403)#cite("rfc6750"). There are two ways to reach the decision. *Local validation* checks a JWT access token against the issuer's cached keys: under RFC 9068 the server checks `typ`, signature, issuer, expiry and that `aud` names it#cite("rfc9068"). *Introspection*, RFC 7662, sends the token to the authorization server, whose answer has one required member, `active`#cite("rfc7662").

#fig(fig-local-vs-remote(), caption: [Two ways to judge a bearer token. Local validation sends nothing per token, so a revoked token stays acceptable until it expires. Introspection sees revocation at the next request and makes every request depend on the provider.])

The common deployment uses short-lived JWT access tokens validated locally, so revocation lag is bounded by token lifetime, and reserves introspection for tokens that must reflect revocation at once. Hellhound offers both#cite("design"). Its local validator defaults to an exact audience, so a token issued for several APIs is refused and one of them cannot replay it at another, and it separates a fourth answer, keys unavailable (503), from a rejected token, because a validator that cannot reach the provider's keys has decided nothing#cite("resource").

Not every issuer follows RFC 9068. #A0, by default, and Entra ID set `typ: JWT` on ID tokens and access tokens alike, and Okta's custom authorization servers set no `typ` on either#cite("profileadr"). Hellhound's validator therefore checks every token under an *access-token profile*: the `typ` values it accepts, the claim that names the client, and the claim that holds the token id. The default profile follows RFC 9068 exactly, with `at+jwt` and a required `client_id` and `jti`; named profiles cover #A0, Okta and Entra ID, and an application can build one for another issuer#cite("resource"). No profile accepts every type. Where `typ` cannot separate the two tokens, a named profile requires a client claim that the issuer's ID tokens lack and checks it before the audience, so an ID token is refused even at an API whose audience is the client id#cite("profileadr"). A profile the application builds gives that guarantee only when the claim it requires is one the issuer's ID tokens do not carry; Hellhound cannot check that choice.

#keyidea[A resource server names the token shape its issuer documents. The accepted types and the required client claim together keep an ID token from passing as an access token.]

== Three Kinds of Logout

#fig(fig-logout(), caption: [Hellhound's logout order. Local custody ends first and is confirmed; revocation and the provider redirect follow and are reported separately, so a failed revocation never restores the session. Back-channel logout, dashed, is not part of Hellhound.])


Logout reaches three parties#cite("rfc7009", "rplogout", "bclogout").


- *Revocation* (RFC 7009) tells the authorization server a token is no longer needed; revoking a refresh token should also invalidate access tokens from the same grant#cite("rfc7009").
- *RP-initiated logout* redirects the browser to the provider's end-session endpoint, preferably with an `id_token_hint`, to end the provider's own session#cite("rplogout").
- *Back-channel logout* lets the provider post a signed logout token directly to each relying party when the person signs out elsewhere#cite("bclogout"). Hellhound does not support it#cite("design").


The order is the point. Local custody is the one part the application controls, so it ends first; a provider that is down cannot then keep the session alive#cite("design").

Logout ends a session, not every token issued in it. RFC 7009 notes that where a server cannot revoke access tokens, they are not invalidated when the refresh token is revoked#cite("rfc7009"), and an API that validates JWTs locally will accept one until it expires: the lag of the figure on local validation. Short access-token lifetimes are what bound it.

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Evidence, Authority and the Honest Unknown]
// ═════════════════════════════════════════════════════════════

#opening[The protocols in this booklet move evidence across trust boundaries: a provider's statement that a person authenticated, a token's statement that a client may act, a browser's statement that it started this login. Each standard adds a binding that stops one way of forging or misdirecting that evidence. What an implementation adds is discipline about the evidence it holds.]

Three habits run through Hellhound. The first is to keep evidence and authority apart: an ID token is not a permission, a session reference is not a session, and a checked claims age is not a grant; the application, which alone knows its users and rules, decides. The second is to let configuration, never observed data, set trust: the algorithm comes from an allowlist rather than the header, the redirect from an exact list, the key set from the current cache rather than a predecessor's. The third is to keep the unknown honest. A request was proven not sent, may have been sent, or was answered; a write happened, was refused, or may have happened; and for the two credentials that cannot safely be sent twice, authorization codes and rotating refresh tokens, "may have" is never treated as "did not".

The library's own ideas follow from those habits. A pending login held in a sealed cookie removes shared capacity that anonymous traffic could exhaust. A refresh reservation with a lease that never frees a possibly used token keeps rotation from turning network faults into sign-outs. A bounded claims read makes the age of permission evidence explicit. An engineer who has followed them can read the equivalent choices in oidcc, openid-client, Spring Security or `x/oauth2` and ask the same questions: where the pending login lives, who may send a refresh token, how old the claims are, and what happens to the answer nobody received.


// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Specifications, papers and other libraries come first; Hellhound's own README, design layer, decision records and source, at version 0.5.0, follow. Bracketed numbers in the text point to these entries.
]

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 8.6pt)
  for (i, (_, title, source, url)) in works.enumerate() {
    block(above: 0.72em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 6.2pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5.4pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
