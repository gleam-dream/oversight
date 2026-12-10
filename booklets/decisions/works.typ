// ─────────────────────────────────────────────────────────────
//  Works cited: one array, numbered by position. `ref(..keys)` gives
//  the bracketed numbers in the text; the list at the end of the
//  booklet renders the same array.
// ─────────────────────────────────────────────────────────────
#import "../shared/theme.typ": src

#let gh = "https://github.com/gleam-dream/decisions/blob/main/"
#let adr(file) = gh + "docs/adr/" + file + ".md"

#let works = (
  // Concepts, standards and comparable systems
  ("aiact", "Regulation (EU) 2024/1689 (Artificial Intelligence Act), Articles 12 and 14", "EUR-Lex", "https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=OJ:L_202401689"),
  ("loa", "Computer Simulation for the Design of Authority in the Adaptive Cruise Control Systems (Table 1: Sheridan's scale of levels of automation)", "Inagaki & Furukawa, Proc. IEEE SMC 2004", "https://www.css.risk.tsukuba.ac.jp/kashin/papers/1/IEEE-SMC2004.pdf"),
  ("humantask", "Web Services – Human Task (WS-HumanTask) Specification Version 1.1, Committee Specification 01", "OASIS, 2010", "https://docs.oasis-open.org/bpel4people/ws-humantask-1.1-spec-cs-01.html"),
  ("sfn", "Discover service integration patterns in Step Functions — Wait for a Callback with Task Token", "AWS documentation", "https://docs.aws.amazon.com/step-functions/latest/dg/connect-to-resource.html"),
  ("langgraph", "Interrupts", "LangGraph documentation", "https://docs.langchain.com/oss/python/langgraph/interrupts"),
  ("openai", "Human-in-the-loop", "OpenAI Agents SDK documentation", "https://openai.github.io/openai-agents-python/human_in_the_loop/"),
  ("statem", "gen_statem", "Erlang/OTP stdlib documentation", "https://www.erlang.org/doc/apps/stdlib/gen_statem.html"),
  ("es", "Event Sourcing", "Martin Fowler, 2005", "https://martinfowler.com/eaaDev/EventSourcing.html"),
  ("immut", "Immutability Changes Everything", "Pat Helland, CIDR 2015", "https://www.cidrdb.org/cidr2015/Papers/CIDR15_Paper16.pdf"),
  ("sql2011", "Temporal features in SQL:2011", "Kulkarni & Michels, SIGMOD Record 41(3), 2012", "https://sigmodrecord.org/publications/sigmodRecord/1209/pdfs/07.industry.kulkarni.pdf"),
  ("cw", "Commercial Security Policies (the Clark–Wilson model, IEEE S&P 1987)", "Cornell CS 513 lecture notes", "https://www.cs.cornell.edu/courses/cs513/2005fa/L12.html"),
  ("saltzer", "The Protection of Information in Computer Systems", "Saltzer & Schroeder, 1975", "https://www.cs.virginia.edu/~evans/cs551/saltzer/"),
  ("xacml", "eXtensible Access Control Markup Language (XACML) Version 3.0, Appendix C.8 First-applicable", "OASIS Standard, 2013", "https://docs.oasis-open.org/xacml/3.0/xacml-3.0-core-spec-os-en.html"),
  ("cedar", "Authorization", "Cedar policy language documentation", "https://docs.cedarpolicy.com/auth/authorization.html"),
  ("github", "About protected branches", "GitHub Docs", "https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches"),
  ("cwe367", "CWE-367: Time-of-check Time-of-use (TOCTOU) Race Condition", "MITRE CWE", "https://cwe.mitre.org/data/definitions/367.html"),
  ("rfc8259", "RFC 8259: The JavaScript Object Notation (JSON) Data Interchange Format", "IETF, 2017", "https://www.rfc-editor.org/rfc/rfc8259"),
  ("e2e", "End-to-End Arguments in System Design", "Saltzer, Reed & Clark, ACM TOCS 1984", "https://web.mit.edu/Saltzer/www/publications/endtoend/endtoend.pdf"),
  ("life", "Life beyond Distributed Transactions: an Apostate's Opinion", "Pat Helland, CIDR 2007", "https://www.cidrdb.org/cidr2007/papers/cidr07p15.pdf"),
  ("stripe", "Idempotent requests", "Stripe API reference", "https://docs.stripe.com/api/idempotent_requests"),
  ("idemkey", "The Idempotency-Key HTTP Header Field (draft-ietf-httpapi-idempotency-key-header-09)", "IETF HTTPAPI Working Group", "https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/"),
  ("outbox", "Pattern: Transactional outbox", "microservices.io", "https://microservices.io/patterns/data/transactional-outbox.html"),
  ("wadler", "Linear types can change the world!", "Philip Wadler, Programming Concepts and Methods, 1990", "https://homepages.inf.ed.ac.uk/wadler/topics/linear-logic.html"),
  ("opaque", "Opaque types", "The Gleam language tour", "https://tour.gleam.run/everything/#advanced-features-opaque-types"),
  ("pgtime", "Date/Time Functions and Operators: Current Date/Time", "PostgreSQL 16 documentation", "https://www.postgresql.org/docs/16/functions-datetime.html"),
  ("pglock", "Explicit Locking: Advisory Locks and Deadlocks", "PostgreSQL 16 documentation", "https://www.postgresql.org/docs/16/explicit-locking.html"),
  ("pgsave", "SAVEPOINT", "PostgreSQL 16 documentation", "https://www.postgresql.org/docs/16/sql-savepoint.html"),
  ("pgerr", "PostgreSQL Error Codes", "PostgreSQL 16 documentation", "https://www.postgresql.org/docs/16/errcodes-appendix.html"),
  ("critique", "A Critique of ANSI SQL Isolation Levels", "Berenson, Bernstein, Gray, Melton, O'Neil & O'Neil, SIGMOD 1995", "https://arxiv.org/pdf/cs/0701157"),
  ("chubby", "The Chubby lock service for loosely-coupled distributed systems", "Mike Burrows, OSDI 2006", "https://storage.googleapis.com/gweb-research2023-media/pubtools/4444.pdf"),
  ("grpc", "Status codes and their use in gRPC", "gRPC documentation", "https://grpc.io/docs/guides/status-codes/"),
  ("sqs", "Using dead-letter queues in Amazon SQS", "AWS documentation", "https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html"),
  ("sidekiq", "Batches", "Sidekiq wiki", "https://github.com/sidekiq/sidekiq/wiki/Batches"),
  // The library
  ("readme", "Decisions — README", "gleam-dream/decisions", gh + "README.md"),
  ("design", "Decisions — design layer", "gleam-dream/decisions", gh + "docs/design/design.typ"),
  ("a1", "ADR 0001: Shape the library as a ledger of appended entries, not an engine and not a Fabric graph", "gleam-dream/decisions", adr("0001-shape-the-library-as-a-ledger-of-entries")),
  ("a2", "ADR 0002: An occurrence is a record, not a process", "gleam-dream/decisions", adr("0002-an-occurrence-is-a-record-not-a-process")),
  ("a7", "ADR 0007: Release at most once rests on the store, never on the value", "gleam-dream/decisions", adr("0007-release-exactly-once-rests-on-the-store")),
  ("a8", "ADR 0008: Time and the record decide, never the delivery of a job", "gleam-dream/decisions", adr("0008-time-and-the-record-decide-never-the-delivery-of-a-job")),
  ("a9", "ADR 0009: Record the reads a model received", "gleam-dream/decisions", adr("0009-record-the-reads-a-model-received-observed-by-default")),
  ("a11", "ADR 0011: A verdict is bound to the showing it was given on", "gleam-dream/decisions", adr("0011-a-verdict-is-bound-to-the-showing-it-was-given-on")),
  ("a12", "ADR 0012: One verdict per validator per standing output", "gleam-dream/decisions", adr("0012-one-verdict-per-validator-per-standing-output")),
  ("a13", "ADR 0013: Policy is versioned data checked against declared facts", "gleam-dream/decisions", adr("0013-policy-is-versioned-data-checked-against-declared-facts")),
  ("a14", "ADR 0014: Each occurrence is judged once against the recommendation", "gleam-dream/decisions", adr("0014-each-occurrence-is-judged-once-against-the-recommendation")),
  ("a15", "ADR 0015: The first build scope", "gleam-dream/decisions", adr("0015-the-first-build-scope")),
  ("a17", "ADR 0017: Ask Fabric for a tool outcome that ends a run", "gleam-dream/decisions", adr("0017-ask-fabric-for-a-tool-outcome-that-ends-a-run")),
  ("a22", "ADR 0022: Contention is its own store error", "gleam-dream/decisions", adr("0022-contention-is-its-own-store-error")),
  ("a24", "ADR 0024: The tally and the replay judge by one rule", "gleam-dream/decisions", adr("0024-the-tally-and-the-replay-judge-by-one-rule")),
  ("a32", "ADR 0032: Sampling hashes the occurrence id", "gleam-dream/decisions", adr("0032-sampling-hashes-the-occurrence-id")),
  ("a39", "ADR 0039: Refusals are classified by four meanings", "gleam-dream/decisions", adr("0039-refusals-are-classified-by-four-meanings")),
  ("a50", "ADR 0050: A trigger is admitted before the model runs", "gleam-dream/decisions", adr("0050-a-trigger-is-admitted-before-the-model-runs")),
  ("a52", "ADR 0052: A gated agent call is handed over and told in a follow-on run", "gleam-dream/decisions", adr("0052-a-gated-agent-call-is-handed-over-and-told-in-a-follow-on-run")),
  ("a53", "ADR 0053: A follow-on run starts fresh from the world as it is", "gleam-dream/decisions", adr("0053-a-follow-on-run-starts-fresh-from-the-world-as-it-is")),
  ("a59", "ADR 0059: An unknown condition asks the policy's default", "gleam-dream/decisions", adr("0059-an-unknown-condition-asks-the-policys-default")),
  ("a60", "ADR 0060: Each fact has one source", "gleam-dream/decisions", adr("0060-each-fact-has-one-source")),
  ("a61", "ADR 0061: A client's verdict is read strictly and outputs stay exact", "gleam-dream/decisions", adr("0061-a-clients-verdict-is-read-strictly-and-outputs-stay-exact")),
  ("a77", "ADR 0077: A bundle is one occurrence whose output is an ordered list of named commands", "gleam-dream/decisions", adr("0077-a-bundle-is-one-occurrence-whose-output-is-an-ordered-list-of-named-commands")),
  ("a78", "ADR 0078: A bundle is pre-judged per item and may hand an item to a delegate point", "gleam-dream/decisions", adr("0078-a-bundle-is-pre-judged-per-item-and-may-hand-an-item-to-a-delegate-point")),
  ("a92", "ADR 0092: An expectation states how it ended", "gleam-dream/decisions", adr("0092-an-expectation-states-how-it-ended")),
  ("a93", "ADR 0093: An expectation has two deadlines", "gleam-dream/decisions", adr("0093-an-expectation-has-two-deadlines")),
  ("a98", "ADR 0098: A key has one door, and every record begins with its expectation", "gleam-dream/decisions", adr("0098-a-key-has-one-door")),
  ("a100", "ADR 0100: An expectation holds its tries, and the last try's failure gives up", "gleam-dream/decisions", adr("0100-an-expectation-holds-its-tries")),
  ("a101", "ADR 0101: One work per delivery, and abandoning a key is an outcome", "gleam-dream/decisions", adr("0101-one-work-per-delivery-and-abandon-is-an-outcome")),
  ("a102", "ADR 0102: Work says what its delivery did, and a trigger is named and observed", "gleam-dream/decisions", adr("0102-work-says-whether-it-tried-and-a-trigger-is-observed")),
  ("core", "src/decisions/policy.gleam (rules, outcomes, who may decide)", "gleam-dream/decisions", gh + "src/decisions/policy.gleam"),
  ("pg", "integrations/decisions_postgres/src/decisions_postgres.gleam", "gleam-dream/decisions", gh + "integrations/decisions_postgres/src/decisions_postgres.gleam"),
)

#let keys = works.map(w => w.at(0))

// Bracketed citation by key, e.g. #sk("a7") or #sk("e2e", "life")
#let sk(..ks) = src(..ks.pos().map(k => {
  let i = keys.position(x => x == k)
  assert(i != none, message: "unknown work: " + k)
  i + 1
}))
