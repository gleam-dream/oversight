#import "../shared/theme.typ": *
#import "figures.typ": *

#show: book.with(
  title: "The Honest Envelope: Email Delivery and Passwordless Verification",
  short-title: "The Honest Envelope")
#set heading(supplement: [Chapter])

// ═════════════════════════════════════════════════════════════
//  WORKS: cited by key with #s("key"); numbered in this order
// ═════════════════════════════════════════════════════════════
#let works = (
  ("rfc5321", "RFC 5321: Simple Mail Transfer Protocol", "IETF, October 2008", "https://www.rfc-editor.org/rfc/rfc5321.html"),
  ("rfc5322", "RFC 5322: Internet Message Format", "IETF, October 2008", "https://www.rfc-editor.org/rfc/rfc5322.html"),
  ("rfc6409", "RFC 6409: Message Submission for Mail", "IETF, November 2011", "https://www.rfc-editor.org/rfc/rfc6409.html"),
  ("rfc2046", "RFC 2046: MIME Part Two: Media Types", "IETF, November 1996", "https://www.rfc-editor.org/rfc/rfc2046.html"),
  ("rfc2047", "RFC 2047: MIME Part Three: Message Header Extensions for Non-ASCII Text", "IETF, November 1996", "https://www.rfc-editor.org/rfc/rfc2047.html"),
  ("rfc3207", "RFC 3207: SMTP Service Extension for Secure SMTP over Transport Layer Security", "IETF, February 2002", "https://www.rfc-editor.org/rfc/rfc3207.html"),
  ("rfc8314", "RFC 8314: Cleartext Considered Obsolete: Use of Transport Layer Security (TLS) for Email Submission and Access", "IETF, January 2018", "https://www.rfc-editor.org/rfc/rfc8314.html"),
  ("durumeric", "Neither Snow Nor Rain Nor MITM: An Empirical Analysis of Email Delivery Security", "Durumeric et al., IMC 2015", "https://research.google/pubs/neither-snow-nor-rain-nor-mitm-an-empirical-analysis-of-email-delivery-security/"),
  ("poddebniak", "Why TLS is better without STARTTLS: A Security Analysis of STARTTLS in the Email Context", "Poddebniak, Ising, Böck, Schinzel, USENIX Security 2021", "https://www.usenix.org/conference/usenixsecurity21/presentation/poddebniak"),
  ("gosmtp", "net/smtp package", "Go standard library", "https://pkg.go.dev/net/smtp"),
  ("lettre", "lettre: enum Tls", "docs.rs", "https://docs.rs/lettre/latest/lettre/transport/smtp/client/enum.Tls.html"),
  ("gensmtp", "gen_smtp: the extensible Erlang SMTP client and server library", "gen-smtp on GitHub", "https://github.com/gen-smtp/gen_smtp"),
  ("rfc7208", "RFC 7208: Sender Policy Framework (SPF), Version 1", "IETF, April 2014", "https://www.rfc-editor.org/rfc/rfc7208.html"),
  ("rfc6376", "RFC 6376: DomainKeys Identified Mail (DKIM) Signatures", "IETF, September 2011", "https://www.rfc-editor.org/rfc/rfc6376.html"),
  ("rfc9989", "RFC 9989: Domain-Based Message Authentication, Reporting, and Conformance (DMARC)", "IETF, May 2026", "https://www.rfc-editor.org/rfc/rfc9989.html"),
  ("gmail", "Email sender guidelines", "Google Workspace Admin Help", "https://support.google.com/a/answer/81126"),
  ("rfc8058", "RFC 8058: Signaling One-Click Functionality for List Email Headers", "IETF, January 2017", "https://www.rfc-editor.org/rfc/rfc8058.html"),
  ("rfc3463", "RFC 3463: Enhanced Mail System Status Codes", "IETF, January 2003", "https://www.rfc-editor.org/rfc/rfc3463.html"),
  ("rfc3464", "RFC 3464: An Extensible Message Format for Delivery Status Notifications", "IETF, January 2003", "https://www.rfc-editor.org/rfc/rfc3464.html"),
  ("pm-api", "API overview: response codes and error codes", "Postmark Developer Documentation", "https://postmarkapp.com/developer/api/overview"),
  ("pm-email", "Sending email with the API", "Postmark Developer Documentation", "https://postmarkapp.com/developer/user-guide/send-email-with-api"),
  ("pm-bounce", "Bounce webhook", "Postmark Developer Documentation", "https://postmarkapp.com/developer/webhooks/bounce-webhook"),
  ("pm-supp", "Suppressions API", "Postmark Developer Documentation", "https://postmarkapp.com/developer/api/suppressions-api"),
  ("rails", "Action Mailer Basics", "Ruby on Rails Guides", "https://guides.rubyonrails.org/action_mailer_basics.html"),
  ("django", "Testing tools: Email services", "Django 5.2 documentation", "https://docs.djangoproject.com/en/5.2/topics/testing/tools/"),
  ("swoosh", "Swoosh.TestAssertions", "HexDocs (Swoosh)", "https://swoosh.hexdocs.pm/Swoosh.TestAssertions.html"),
  ("nist", "SP 800-63B-4: Authentication and Authenticator Management", "NIST", "https://pages.nist.gov/800-63-4/sp800-63b.html"),
  ("nist-final", "SP 800-63B-4 (Final), publication record", "NIST Computer Security Resource Center", "https://csrc.nist.gov/pubs/sp/800/63/b/4/final"),
  ("owasp-auth", "Authentication Cheat Sheet", "OWASP Cheat Sheet Series", "https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html"),
  ("owasp-forgot", "Forgot Password Cheat Sheet", "OWASP Cheat Sheet Series", "https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html"),
  ("phx", "mix phx.gen.auth", "HexDocs (Phoenix)", "https://phoenix.hexdocs.pm/mix_phx_gen_auth.html"),
  ("phx-token", "phx.gen.auth schema_token.ex.eex (Phoenix 1.8.15)", "phoenixframework/phoenix on GitHub", "https://github.com/phoenixframework/phoenix/blob/bd1801833b4fd7ceb02497cc7ba2d05e9bd391c8/priv/templates/phx.gen.auth/schema_token.ex.eex"),
  ("ash", "DSL: AshAuthentication.Strategy.MagicLink", "HexDocs (AshAuthentication)", "https://ash-authentication.hexdocs.pm/dsl-ashauthentication-strategy-magiclink.html"),
  ("safelinks", "Complete Safe Links overview for Microsoft Defender for Office 365", "Microsoft Learn", "https://learn.microsoft.com/en-us/defender-office-365/safe-links-about"),
  ("pg-time", "Date/Time Functions and Operators: Current Date/Time", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/functions-datetime.html"),
  ("pg-select", "SELECT: The Locking Clause", "PostgreSQL Documentation", "https://www.postgresql.org/docs/current/sql-select.html"),
  ("rfc2104", "RFC 2104: HMAC: Keyed-Hashing for Message Authentication", "IETF, February 1997", "https://www.rfc-editor.org/rfc/rfc2104.html"),
  ("rfc4648", "RFC 4648: The Base16, Base32, and Base64 Data Encodings", "IETF, October 2006", "https://www.rfc-editor.org/rfc/rfc4648.html"),
  ("readme", "Correio README", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/README.md"),
  ("d-found", "Correio design: foundation", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/design.typ"),
  ("d-deliv-ctx", "Correio design: delivery vocabulary", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/delivery/CONTEXT.typ"),
  ("d-pwl-ctx", "Correio design: passwordless vocabulary", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/passwordless/CONTEXT.typ"),
  ("d-deliv", "Correio design: delivery", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/delivery/design.typ"),
  ("d-pwl", "Correio design: passwordless", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/passwordless/design.typ"),
  ("d-demo", "Correio design: browser demo", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/design/demo/design.typ"),
  ("adr-sep", "Decision record: separate delivery and authentication", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/adr/0001-separate-delivery-and-authentication.md"),
  ("adr-retry", "Decision record: adapters never retry and keep outcomes distinct", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/adr/0008-adapters-never-retry-and-keep-outcomes-distinct.md"),
  ("adr-inc", "Decision record: the memory store runs under the application's supervisor", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/adr/0012-memory-store-runs-under-the-application-supervisor.md"),
  ("adr-browser", "Decision record: the demo binds challenges to the initiating browser", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/adr/0007-demo-binds-challenges-to-the-initiating-browser.md"),
  ("adr-mailbox", "Decision record: development mailbox inspection reads a caller-owned capture", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/docs/adr/0002-development-mailbox.md"),
  ("src-store", "correio/passwordless/store.gleam", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/src/correio/passwordless/store.gleam"),
  ("src-postmark", "correio_postmark.gleam", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/adapters/correio_postmark/src/correio_postmark.gleam"),
  ("src-postgres", "correio_postgres.gleam", "gleam-dream/correio on GitHub", "https://github.com/gleam-dream/correio/blob/main/adapters/correio_postgres/src/correio_postgres.gleam"),
)
#let work-number = works.enumerate().map(((i, w)) => (w.at(0), i + 1)).to-dict()
#let s(..keys) = src(..keys.pos().map(k => work-number.at(k)))

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 24mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · Erlang/OTP · Correio", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 42pt, fill: paper)[The Honest\ Envelope]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Transactional email, passwordless challenges,\ and what a sender can truthfully know]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("SMTP · MIME · TLS · DKIM · Outcomes · Challenges · Recovery", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A guide to email and email authentication", fill: gold, tracking: 0.3em)
    #v(8mm)
    #text(font: serif, size: 28pt, fill: navy)[The Honest Envelope]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      How mail travels, what a sender can observe,\ and how to prove possession of an address]
    #v(10mm)
    #text(fill: gold, size: 9pt)[◆ #h(6pt) ◆ #h(6pt) ◆]
  ]
  #v(1.3fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Code samples are Gleam, typeset with Rust syntax highlighting. They match Correio 0.3.0.])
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

#pagebreak(to: "odd")
#counter(page).update(1)

// ═════════════════════════════════════════════════════════════
= How Email Travels
// ═════════════════════════════════════════════════════════════

#opening[Almost everything an application believes about "sending an email" is an inference. It hands a message to a server it trusts, and that server passes it on, possibly many times and possibly days later, to servers the application will never see. Correio, a Gleam library for transactional email and passwordless verification, is built on one discipline: report only what was observed. This chapter sets out what actually happens to a message, because that defines what can be observed at all.]

== Two Documents: the Envelope and the Content

Internet mail rests on two companion standards. RFC 5321 defines the Simple Mail Transfer Protocol (SMTP), the conversation that moves a message one hop#s("rfc5321"). RFC 5322 defines the message itself: header fields such as `From`, `To` and `Subject`, a blank line, and a body. It covers only "the format and some of the semantics of message contents", leaving the envelope to the transport#s("rfc5322").

The separation is easy to forget. In an SMTP transaction the client names a return path with `MAIL FROM`, each recipient with `RCPT TO`, and only then sends the content after `DATA`#s("rfc5321"). Servers route on that envelope. The `To` and `Cc` header fields are, as far as transport is concerned, text for the reader. A blind copy is simply an address that appears in the envelope and nowhere in the content, which is one of the treatments of `Bcc` that RFC 5322 allows#s("rfc5322").

#fig(fig-envelope(), caption: [One message seen twice. The envelope lists every mailbox that will receive a copy, the blind recipient included, and the return path for bounces. The content is what the reader sees, and never names the blind recipient.])

Correio models both views. A message value holds the sender, recipients by role, subject, body, headers and attachments; the envelope is derived from it, includes blind recipients, and can carry an envelope sender that differs from `From`. The serialized message never contains a `Bcc` field#s("d-deliv").

== Submission and Relay

A message usually crosses several servers. The application hands it to a *submission server*, which passes it to an outbound transfer agent; that agent looks up the recipient domain's MX records, relays the message over port 25, and the receiving domain finally delivers it into a mailbox. RFC 6409 separated the first hop from the rest. Submission, normally on port 587, authenticates the client and may repair a message, for instance by adding a missing `Message-ID`; relay between servers is left unchanged#s("rfc6409"). A submission server knows who you are because you logged in. A relay knows only which address connected.

#fig(fig-path(), caption: [The path of one message. An SMTP sender and an HTTP provider API both end at the first hop. Everything to the right, including the provider's queue and retries, the recipient's filters and any later bounce, happens after the sending code has returned.])

Transactional email providers sell exactly that first hop and what follows it. An application either speaks SMTP to the provider's submission server or calls an HTTP API, such as Postmark's `/email` endpoint, which accepts JSON and answers with an identifier for the message#s("pm-email"). Either way, the sending code talks to one server, and its result describes that conversation only. Correio's design states the limit as a rule: "A provider acceptance receipt is not inbox delivery"#s("d-deliv").

#keyidea[A sender sees one hop. Relay, filtering, foldering and bouncing all happen after the first server's reply, out of sight of the code that called `send`.]

== The SMTP Conversation and MIME

An SMTP exchange is a short sequence of commands and three-digit replies. A reply beginning with 2 is success, 4 a transient failure that may succeed if repeated, and 5 a permanent failure#s("rfc5321"). The content ends with a line holding a single period, so lines that begin with a period are sent with it doubled; RFC 5321 calls this transparency#s("rfc5321").

The content itself is usually a MIME tree. Text outside ASCII appears in header fields as *encoded words* such as `=?UTF-8?B?…?=`, permitted in subjects and display names but never inside an address#s("rfc2047"). A body that offers both plain text and HTML is a `multipart/alternative`, whose parts are ordered from plainest to richest, because "the best choice is the LAST part of a type supported by the recipient system's local environment"#s("rfc2046").

#fig(fig-mime-tree(), caption: [The MIME tree for a text-and-HTML message with an inline logo and a PDF attachment. Plain text comes first and HTML last; inline images sit beside the HTML that refers to them by `cid:`.])

The oldest vulnerability here is *header injection*. If an application builds header lines by concatenating strings, a subject containing a line break becomes two fields, and the second, perhaps a `Bcc`, is chosen by whoever supplied the input. Correio removes the possibility at construction: a message is an opaque value whose constructors refuse control and line-separator characters in subjects and display names, and whose custom headers cannot override structural fields#s("d-deliv"). Size and recipient limits are checked in an *admission* step, so a message that cannot be sent is refused "before any provider request occurs"#s("d-deliv").

#codefile("composing a message")[
```rust
let assert Ok(from) =
  address.parse("hello@example.com")
  |> result.try(address.named(_, "Correio Store"))
let assert Ok(to) = address.parse("reader@example.com")
let assert Ok(audit) = address.parse("audit@example.com")

let assert Ok(mail) =
  message.new(from, to, "Your order",
    message.Alternative("Ready.", "<p>Ready.</p>"))
let mail = message.add_bcc(mail, audit)  // envelope only
```
]

// ═════════════════════════════════════════════════════════════
= Securing the Hop
// ═════════════════════════════════════════════════════════════

#opening[SMTP predates encryption on the Internet. Mail adopted TLS in two ways: by upgrading a cleartext connection with a STARTTLS command, or by speaking TLS from the first byte on a dedicated port. The difference looks like plumbing, but it decides whether an attacker on the path can switch encryption off.]

== STARTTLS and the Stripping Attack

RFC 3207 added TLS to SMTP as an extension: the server advertises `STARTTLS`, the client sends the command, and both negotiate TLS on the same connection#s("rfc3207"). The RFC itself names the weakness: "A man-in-the-middle attack can be launched by deleting the "250 STARTTLS" response from the server", and so clients "MUST be able to be configured to require successful TLS negotiation"#s("rfc3207"). A client that instead tries TLS and falls back to cleartext is exactly what the attack needs.

#fig(fig-strip(), caption: [STARTTLS stripping. An attacker deletes one line from the server's reply. An opportunistic client continues in cleartext and sends its credentials; a client that requires STARTTLS refuses to continue.])

Measurements confirmed the risk. In 2015 Durumeric and colleagues surveyed more than 700,000 SMTP servers: only 35% configured encryption, policies commonly failed open, and in seven countries more than 20% of inbound Gmail messages arrived in cleartext because of network attackers#s("durumeric"). In 2021 Poddebniak, Ising, Böck and Schinzel reported more than 40 STARTTLS issues across 28 clients and 23 servers and concluded that STARTTLS "is error-prone to implement, under-specified in the standards, and should be avoided"#s("poddebniak").

== Implicit TLS

RFC 8314, "Cleartext Considered Obsolete", tells clients to connect with *implicit TLS* "in preference to connecting to the "cleartext" port and negotiating TLS using the STARTTLS command", assigning port 465 to submission over TLS while asking implementations to support both during the transition#s("rfc8314"). With implicit TLS there is nothing to strip: the first bytes are a handshake, and a client that cannot verify the certificate has nothing to fall back to. The RFC "does not address the use of TLS with SMTP for message relay"#s("rfc8314"), which is one reason the first hop, where the client picks the server and can insist, is where encryption can actually be enforced.

#figure(kind: table, supplement: "Table", placement: auto, caption: [What SMTP clients do when TLS is not offered.],
  table(
    columns: (22%, 1fr, 30%),
    table.header[Library][Modes][Default or note],
    [Go `net/smtp`], [`SendMail` "switches to TLS if possible"; `PlainAuth` sends credentials only over TLS or to localhost], [Opportunistic; the package is frozen#s("gosmtp")],
    [Rust lettre], [`None`, `Opportunistic`, `Required`, `Wrapper` (implicit TLS)], [Documents opportunistic mode as open to downgrade#s("lettre")],
    [Erlang gen_smtp], [`tls`: `always`, `never`, `if_available`], [`if_available` by default#s("gensmtp")],
    [Correio], [STARTTLS required, implicit TLS, or plaintext to loopback only], [No opportunistic mode; never plaintext credentials#s("d-deliv")],
  ))

Correio takes the strict position, since an optional security property is one an attacker can turn off: its configurations name a mode, verify the certificate and host name, and allow plaintext only to loopback test servers, without credentials#s("d-deliv").

// ═════════════════════════════════════════════════════════════
= What a Sender Can Know
// ═════════════════════════════════════════════════════════════

#opening[Most mail libraries return success or an error. That hides a third possibility every distributed system eventually meets: the request may have taken effect and the reply been lost. Guess "failed" and retry, and the customer receives two invoices. Guess "sent", and a message that never left is reported as delivered. Correio's first idea is to refuse to guess.]

== The Lost Acknowledgement

SMTP has this window built in. After the client sends the final period, the server must "accept responsibility" for the message once it says yes; RFC 5321 asks receivers to answer quickly "to avoid receiving duplicate messages as the result of timeouts", and notes that a spurious timeout at that point "would typically result in delivery of multiple copies of the message"#s("rfc5321"). An HTTP provider API has the same window: once the request body has left, a dropped connection says nothing about whether the provider queued the message.

The useful question is therefore not "did it fail?" but "how far did it get?". Until the first byte of content leaves the client, a failure proves non-delivery and a retry is safe. After that, until a reply arrives, nothing is proven either way.

#fig(fig-phases(), caption: [How an SMTP exchange can end. Before content leaves the client, any interruption means nothing was submitted. After it, until the server's reply, an interruption is unknown. A reply code to the envelope or the content is a definite rejection.])

== Four Outcomes

Correio's senders are plain functions from a message to one of four outcomes, each stating an observation#s("d-deliv"):

- `Accepted`: the provider accepted the submission. A receipt carries the `Message-ID` and the provider's identifier.
- `NotSent`: submission did not occur, with a reason such as an invalid message, a refused TLS handshake or a deadline.
- `Rejected(Temporary | Permanent)`: the provider refused.
- `OutcomeUnknown`: submission may have occurred.

The glossary is precise about what these words exclude; it rejects the phrase "delivery status" because it "implies inbox arrival, which no outcome establishes"#s("d-deliv-ctx"). And no adapter retries: "No adapter and no library path retries a submission after possible transmission", because a retry can deliver a duplicate and "the library cannot know whether the application tolerates one"#s("adr-retry").

#codefile("acting on an outcome")[
```rust
case sender(mail) {
  delivery.Accepted(receipt) -> record(receipt)  // not inbox delivery
  delivery.NotSent(_) -> retry_safely()
  delivery.Rejected(delivery.Temporary) -> retry_later()
  delivery.Rejected(delivery.Permanent) -> give_up()
  delivery.OutcomeUnknown -> investigate()  // never resend blindly
}
```
]

The same honesty applies to HTTP. A 2xx status says the request succeeded, not that a message was queued. Postmark answers with `ErrorCode` 0 and a `MessageID` on success, and documents errors such as 10 for a bad token and 406 for an inactive recipient#s("pm-api", "pm-email"). Correio's adapter accepts only when both the code and a usable identifier are present, reports a refused token as `NotSent`, because Postmark refuses it before judging the message, reports its maintenance reply (503, `ErrorCode` 100) as a temporary rejection, and reports other server errors and malformed successes as unknown#s("src-postmark", "d-deliv").

== Retries Belong to the Application

In practice transactional mail is usually sent from a background job. Rails, for example, offers `deliver_later`, "backed by Active Job"#s("rails"), and the job queue's retry policy then decides what happens on failure. That is where the four outcomes matter. A `NotSent` or temporary rejection can be retried. An `OutcomeUnknown` needs a decision only the application can make: tolerate a duplicate, which is harmless for a sign-in link, or reconcile with the provider first, which a payment receipt may deserve. Correio's design keeps scheduling, outboxes and retries out of the library for this reason, and adds that retrying an unknown outcome is safe only under an explicit duplicate policy or a provider's documented idempotency#s("d-deliv").

#antipattern(
  [Wrapping a send in a job that retries on any error, so a timeout after the content was sent is resubmitted automatically.],
  [The provider may already have queued the first copy. Recipients get duplicates, and with time-limited content two valid codes can arrive.],
  [Retry only outcomes that prove nothing was submitted, and route unknown outcomes to an explicit policy.],
)

// ═════════════════════════════════════════════════════════════
= Deliverability, Bounces and Testing
// ═════════════════════════════════════════════════════════════

#opening[SMTP originally let any machine claim to send mail from any address. The industry's answer is a set of policies published in DNS that let a receiving server ask whether a message really came from the domain it names. These mechanisms now decide whether transactional email reaches the inbox at all, and they belong to the sending infrastructure rather than to any library.]

== SPF, DKIM and DMARC

The *Sender Policy Framework*, RFC 7208, lets a domain list the hosts allowed to send with that domain in the SMTP `MAIL FROM` identity; a receiver checks the connecting address and gets a result such as pass, fail or softfail#s("rfc7208"). SPF authenticates the envelope sender, not the `From` the reader sees.

*DomainKeys Identified Mail*, RFC 6376, signs the content instead#s("rfc6376"). The signer canonicalizes the body and hashes it into the `bh=` tag, then signs a hash over the header fields named in the `h=` tag (which must include `From`) together with the signature field itself, using a private key. The `d=` tag names the signing domain and `s=` a selector; a verifier fetches the public key from DNS at `selector._domainkey.domain` and checks both hashes#s("rfc6376"). Because the signature travels with the message, it survives relaying, and selectors let a domain rotate keys or delegate signing to a provider.

Neither mechanism says anything about the visible `From` address. *DMARC* closes the gap with *identifier alignment*: a message passes when an SPF-validated domain or a valid DKIM `d=` domain aligns with the `From` domain, strictly or within the same organizational domain, and the domain owner publishes a policy of `none`, `quarantine` or `reject`#s("rfc9989"). The current specification, RFC 9989, was published in May 2026 and obsoletes RFC 7489#s("rfc9989").

#fig(fig-alignment(), caption: [Three checks on one message. SPF validates the envelope sender's domain against the connecting address; DKIM validates the signing domain; DMARC passes when either aligns with the `From` domain the reader sees.])

These checks are no longer optional. Since February 2024 Gmail requires every sender to personal Gmail accounts to use SPF or DKIM, TLS and well-formed RFC 5322 messages and to keep reported spam below 0.3%; senders of more than 5,000 messages a day need both SPF and DKIM, plus DMARC with alignment and one-click unsubscribe for marketing mail#s("gmail"). One-click unsubscribe, RFC 8058, is a `List-Unsubscribe` HTTPS URI plus a `List-Unsubscribe-Post` field, both covered by the DKIM signature#s("rfc8058").

A typical deployment therefore looks like this: the application's domain publishes SPF and DMARC, delegates a DKIM selector and a return-path subdomain to the provider, and the provider signs and sends. The library's part is to produce well-formed content, let the operator control the envelope sender, and pass custom headers such as `List-Unsubscribe` through intact, which is what Correio does#s("d-deliv").

== Bounces and Suppression

A recipient can be refused in two places. During the exchange, a server answers `RCPT TO` or the end of `DATA` with a 5yz code, refined by RFC 3463 into codes such as `5.1.1`, "bad destination mailbox address"#s("rfc3463"). That becomes a synchronous rejection. More often the first hop accepts the message and a later server refuses it; the failure then comes back as a *delivery status notification*, a `multipart/report` message sent to the original `MAIL FROM` address with a null return path so that reports never trigger reports#s("rfc3464").

#fig(fig-bounce(), caption: [Two ways a recipient fails. A refusal inside the exchange is known before `send` returns. A bounce after acceptance arrives later, names the original send, and usually leads to suppression, which turns the next send into a synchronous refusal.])

Providers turn these into events. Postmark's bounce webhook reports the bounced address, the bounce type and the original `MessageID`, and whether the address was deactivated#s("pm-bounce"); suppression lists, kept per message stream, record hard bounces, spam complaints and manual suppressions#s("pm-supp"), and a later send to a suppressed address is refused as an "Inactive recipient"#s("pm-api"). The operational lesson is that `Accepted` is the start of a send's story, not its end. Applications that ignore bounces keep mailing dead addresses, and their reputation, and with it every other message, suffers.

Correio provides no bounce processing#s("readme"). What it provides is the correlation key: receipts carry the `Message-ID` written into the message, or the provider's identifier, "for matching later bounces and replies"#s("readme").

== Testing Without a Provider

A sign-in flow crosses a process boundary twice: the code that requests a link and the code that consumes it are joined only by an email. Testing that flow without a provider means replacing the transport with something that records messages, and how the recording is scoped matters as soon as tests run in parallel.

The common pattern is a shared outbox. Django's test runner swaps in a backend that stores each message in `django.core.mail.outbox` and empties it at the start of each test case#s("django"). Swoosh's test adapter supports assertions such as `assert_email_sent` and a global mode in which the test process sees emails "regardless of which process sent them", at the cost that such tests cannot run asynchronously#s("swoosh"). A shared outbox forces a choice between serial tests and tests that can see each other's mail.

Correio replaces the shared outbox with an owned one. A *capture* is a bounded recorder that a test starts and passes to the code under test as an ordinary sender; "A global mailbox would make concurrent consumers interfere with one another"#s("adr-mailbox"). A *checkpoint* marks a position in that capture, and helpers wait, with a bounded timeout, for the first matching message after it. Clearing a capture never rewinds positions, so an earlier message to the same address can never satisfy a later assertion#s("d-deliv").


Development inspection raises a security question most preview tools ignore. Captured mail holds live sign-in links and untrusted HTML, and rendering it in the application's origin "would give content authority over application sessions"#s("adr-mailbox"). Correio's optional mailbox handler shows only attribute-free formatting tags, inside a sandboxed frame with a restrictive content security policy, so opening a sign-in message never requests its link#s("d-deliv").

// ═════════════════════════════════════════════════════════════
= Passwordless Authentication
// ═════════════════════════════════════════════════════════════

#opening[Every password-reset flow already contains a passwordless login: whoever can read the reset email can take the account. Magic links and emailed codes make that explicit and drop the password. The idea is widely deployed and easy to overstate. This chapter sets out what it proves, how the standards treat it, and how its browser flow is built safely.]

== What Possession of an Address Proves

A magic link is a URL carrying a random secret; an email code is a short number. Both prove that someone could recently read mail sent to an address. The secret has travelled through the provider's queue, relays, the recipient's server, any link scanner, and a mailbox protected by its own password.

NIST's Digital Identity Guidelines, SP 800-63B-4, final since July 2025#s("nist-final"), draw the line sharply: "Email SHALL NOT be used for out-of-band authentication", because it is exposed to access with only a password, interception at intermediate servers and rerouting through DNS spoofing. The same text exempts "Confirmation codes that are sent to validate email addresses or are issued as recovery codes"#s("nist").

#pullquote[An emailed secret proves possession of an address. Whether that is enough to sign someone in is a policy decision, and it belongs to the application.]

Correio adopts that framing. A successful verification yields *verification evidence*, "Opaque evidence of confirmed challenge consumption" carrying the application's subject, destination, purpose, scope and authentication time. "It is not an OIDC identity or a permission grant"#s("d-pwl-ctx"). The library supplies a fact; the application decides what it is worth.

== Two Halves That Do Not Know Each Other

Correio's most visible architectural choice is that delivery and verification are independent. Issuing a challenge returns the secret; it does not send email. The application composes the secret into a message and hands it to any sender. "Verification never sends email and delivery never consumes a challenge"#s("d-found"), because email delivery is reusable outside authentication and neither side should own the other's lifetimes#s("adr-sep").

#fig(fig-flow(), caption: [A magic-link sign-in as an application composes it. Correio's parts, shaded, issue and verify. The rate limit, account lookup, message, landing page, confirmation and session belong to the application.])

Most frameworks fold all of this into one authentication system. Phoenix 1.8's `phx.gen.auth` generates magic-link login into the application: 32 random bytes, hashed with SHA-256 before storage, valid for 15 minutes, and accepted only while the account's email still matches the address the token was sent to#s("phx-token"). It "does not attempt to protect from" user enumeration#s("phx"). AshAuthentication's magic-link strategy defaults to a ten-minute lifetime, revokes tokens once used, and offers `require_interaction?` to put sign-in behind a POST#s("ash"). Correio sits lower down: it owns only the challenge, and leaves accounts, sessions and browser policy to the application.

== Links in a Hostile Inbox

Mail security products open links. Microsoft's Safe Links scans URLs before delivery, and URLs without a valid reputation "are detonated asynchronously in the background"#s("safelinks"). A link whose GET request signs the user in is consumed by the scanner, which receives the session.

#fig(fig-scanner(), caption: [A scanner versus a sign-in link. If the GET consumes the challenge, the scanner wins. If the GET only lands on a page, the user's intentional POST consumes it.])

The defence is to make the link land rather than act. Correio's demo application records the secret in the initiating browser's pending state and redirects to a confirmation page; only a form POST with a matching origin and CSRF token verifies, because "Mail scanners and link previewers open links"#s("adr-browser"). It binds each challenge to the browser that asked, using a `SameSite=Lax` cookie so that a navigation from webmail carries it#s("adr-browser"). Two OWASP rules complete the picture: never build the link from the request's `Host` header, and keep secret-bearing pages out of `Referer` headers with `no-referrer`#s("owasp-forgot").

// ═════════════════════════════════════════════════════════════
= Designing a Challenge
// ═════════════════════════════════════════════════════════════

#opening[A challenge is a small thing: a random secret, a deadline and a counter, bound to a purpose and an address. Each part has its own failure mode, and the parts interact.]

== Entropy and Attempts

A link secret can be long because nobody types it. Correio's carry 256 random bits in URL-safe base64#s("d-pwl", "rfc4648"). A code must be typed, so it is short, and its safety comes from bounding guesses. NIST requires at least six decimal digits, at most 100 consecutive failures, and rate limiting for any secret shorter than 64 bits#s("nist"). Correio's codes have 6 to 10 digits, drawn without the bias that `byte mod 10` would introduce, and a challenge accepts five wrong answers by default#s("d-pwl").

#fig(chart-entropy(), caption: [How likely one challenge is to fall to blind guessing, on a logarithmic scale. Short codes are safe only because attempts are bounded. These are per-challenge figures: an attacker who can request many challenges multiplies them.])

The caption's last sentence is the operational point. NIST says "Generating a new authentication secret SHALL NOT reset the failed authentication count"#s("nist"). An attempt budget per challenge is necessary, but if anyone can request a fresh code at will, each one brings a fresh budget. Issuance must be limited per destination and per origin, which Correio leaves to the application; its demo allows three requests per destination and twenty per origin each minute#s("d-demo").

== Storing a Verifier, Not the Answer

A row that holds the answer lets every database reader sign in. Hashing helps for long tokens, which is why Phoenix stores a SHA-256 hash#s("phx-token"), but a six-digit code has only a million values and a plain hash can be reversed by trying them all. A *keyed* hash fixes this. Correio computes an HMAC#s("rfc2104") under an application secret over the challenge's bindings and the answer, each field prefixed with its length so no two lists encode alike, and stores only the result; "Raw answers are never persisted"#s("d-pwl"). A reader of the table cannot test codes without the key, and a verifier for one challenge, purpose or address is useless for another.

#fig(fig-verifier(), caption: [The anatomy of a challenge. The identifier and link secret are random tokens. The store keeps an HMAC, keyed by the application, over the bindings and the answer, never the answer itself.])

== Expiry, Binding and Enumeration

Validity defaults to ten minutes, which matches NIST's ten-minute window for out-of-band authentication#s("d-pwl", "nist"). A challenge binds the application's subject, a scope, a purpose and the destination. Verification must present the destination again, compared exactly, so a correct answer for another address is refused and the challenge survives#s("d-pwl"). Ended challenges are kept for a retention period, so a reused link is refused as consumed rather than unknown, and a caller who lost a reply can still learn its outcome, as the next section explains.

Finally, an endpoint that says "no account with that address" tells an attacker which addresses exist. OWASP recommends the same response for both cases, "If that email address is in our database, we will send you an email", and similar timing on both paths#s("owasp-auth"). Correio never looks up accounts, so "No user enumeration or account linking occurs inside the package"#s("d-pwl"); the defence lives where the knowledge is.

#codefile("issuing and verifying a code")[
```rust
let assert Ok(auth) =
  passwordless.new(store, "example-app", "login", key)
let assert Ok(challenge) =
  passwordless.issue(auth, AccountId(42), "alice@example.com",
    passwordless.EmailCode(8))
// … the application emails passwordless.challenge_answer(challenge)
case passwordless.verify(auth, id, "alice@example.com", answer) {
  Ok(evidence) -> publish_session(passwordless.subject(evidence))
  Error(reason) -> refuse(reason)
}
```
]

== Why Single Use Is Hard

A single-use secret is single use only if two simultaneous presentations cannot both succeed, if one that arrives just after expiry is refused, and if a lost reply does not tempt the caller into a second attempt. These are concurrency and failure problems, and they are where Correio's second idea lives.

=== Read the clock under the lock

The usual implementation is a conditional update: read the token, check its expiry in application code, then mark it used if it is still unused. The gap is the clock. The caller reads the time before it holds the row; if it then waits for a lock held by another request, the challenge can expire during the wait, and the caller acts on its stale reading.

#fig(fig-cas(), caption: [Two places to read the clock. On the left the caller reads the time, waits, and consumes an expired challenge. On the right the store reads the time after it holds the row, and the same timing is refused.])

Correio's storage contract is therefore not a generic compare-and-set. A store must "serialize each command, sample milliseconds since Unix epoch after acquiring serialization, and return Unknown for ambiguous writes"#s("src-store"); one shared transition decides, under that serialization, whether the answer is right, the challenge live and the attempt budget left#s("src-store"). In PostgreSQL this means locking the row with `FOR UPDATE`#s("pg-select") and then reading `clock_timestamp()`, which "returns the actual current time", rather than `now()`, which returns the start of the transaction and would still show the pre-wait time#s("pg-time", "src-postgres"). Concurrent presentations then line up on the row: the first consumes, every later one is refused. Cleanup of expired rows uses `SKIP LOCKED`, the clause PostgreSQL documents for many consumers working through a queue-like table without contending for the same rows#s("pg-select", "src-postgres").

#keyidea[Expiry is a property of the moment of consumption, so whoever owns that moment must read the clock. A sample taken before the lock is a prediction, not an observation.]

=== Commands with identity

Serialization solves races, not lost replies. If the store commits a consumption and the reply never arrives, the caller cannot tell what happened, and asking again with the same answer is wrong both ways: a success is refused as already consumed, and a wrong answer spends a second attempt.

Correio gives every operation an identity before attempting it. Each verification carries a fresh command identifier; when storage reports an unknown outcome, the caller receives a *recovery handle* holding that exact command. Resolving the handle resends the same command, and the store recognises it: if this command consumed the challenge, it returns the original evidence with the original authentication time; if it was a wrong answer, it does not spend another attempt#s("d-pwl", "src-store"). "Recovery never extends the authentication lifetime or creates another consumption"#s("d-pwl"). Issue and revoke work the same way, so a recovered issue inserts the same challenge with the same answer rather than a new one.

#fig(fig-recovery(), caption: [Recovering a committed verification. The store consumed the challenge under command `c1` and the reply was lost. Recovery resends `c1`, the store recognises its own winner, and the application receives the original evidence.])

The idea extends across restarts. An in-memory store loses its rows when it restarts, including the record that a challenge was consumed; a recovery handle replayed afterwards could recreate a used challenge. Correio's memory store therefore starts each lifetime with a new unguessable *incarnation*, stamps it into issue commands, and refuses commands from another incarnation, which "makes that replay impossible instead of detecting it"#s("adr-inc"). It is the same pattern as a fencing token in a distributed lock: a stale actor's command carries a mark the current authority can refuse.

Evidence also survives the application's own failures. If publishing a session fails after verification succeeded, the application retries publication with the verification's identity as its idempotency key and "never verifies the consumed answer again"#s("d-pwl").

#keyidea(title: "The pattern")[Give each effect a stable identity before attempting it. An uncertain outcome is then resolved by asking about that identity, not by repeating the effect.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion: Report What Was Observed]
// ═════════════════════════════════════════════════════════════

#opening[Correio is two small libraries in one repository, one that writes and submits messages and one that issues and checks challenges. They share no code path and no transaction. What they share is a habit: a result should state what was observed, and nothing more.]

On the delivery side that habit gives four outcomes. `Accepted` means the first hop said yes, not that a person read the message. `NotSent` means nothing reached the provider, which is exactly what makes a retry safe. `OutcomeUnknown` exists because SMTP and HTTP both have a window in which the answer to the important question can be lost. The same habit refuses opportunistic TLS, which would let an attacker choose whether a submission is encrypted, and refuses messages that cannot be written faithfully before any byte is sent.

On the verification side the habit gives evidence instead of identity. A consumed challenge proves that someone could read mail sent to an address, recently, for one purpose; NIST declines to call that out-of-band authentication, and Correio declines to call it an identity. Inside its boundary the library is strict: verifiers keyed so a database reader learns nothing, expiry read by whoever holds the row, and recovery that asks about the original command instead of repeating it.

The lesson reaches beyond email. Whenever a system hands an effect to something it does not control, it should give the effect an identity first, distinguish "did not happen" from "may have happened", never repeat what it cannot prove failed, and leave policy to the code that knows the cost of a mistake.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#block(below: 1.2em)[
  #set par(first-line-indent: 0pt)
  #set text(size: 9pt, fill: slate)
  Entries 1–38 are specifications, papers, official documentation and other implementations. Entries 39–53 are Correio's README, design documents, decision records and source at version 0.3.0, with its adapters at 0.2.1. Bracketed numbers in the text point to them.
]

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 8.6pt)
  for (i, (key, title, source, url)) in works.enumerate() {
    block(above: 0.72em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 6.2pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5.4pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
