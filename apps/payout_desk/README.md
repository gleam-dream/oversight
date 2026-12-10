# payout_desk

[![CI](https://github.com/gleam-dream/oversight/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/gleam-dream/oversight/actions/workflows/ci.yml)
[![Gleam](https://img.shields.io/badge/Gleam-FFAFF3?logo=gleam&logoColor=000000)](https://gleam.run/)

A marketplace pays its sellers. A Fabric support agent investigates a seller's
request after a disputed order and proposes a payout. Its policy hands the
`propose_payout` call over to a `decisions` decision point and the run ends: the call
pays nothing, and no approval is left to expire. A request is taken only for an order
of its own seller: `app.request` answers a typed refusal (`jobs.NotRequested`) for an
unknown order, another seller's order, an id that is too long or an id already taken by
another request, and records nothing. One request holds an order until it ends unpaid, so a
won dispute is paid once: a request for an order another request holds, open or paid, is
refused, also when the two arrive at once.
`app.request` does not authenticate anyone: its caller must authenticate the requester
and pass that identity as `requested_by`, which the application trusts as given. The request is expected
at the `payout` point under its own key when it is admitted, until its deadline
(`Settings.expected_for`, 48 hours by default), and the call is admitted
under that key, with the reads the model received, by the recommender version that
handed it over. The call holds an amount and a reason: the application writes the
payout's seller and order from the request, the proposal has no field for either, and
the release check refuses a payout that is not for its request; the queue and the card
tell finance so, with the reason, so that it is rejected and not approved in vain. The agent's reads are declared with `tool.read`, so one run reads one
world; `decisions_fabric` derives the reads from the ended run's record and keeps their
content as evidence in the transaction that files the call. A run that fails, or
whose call cannot be filed (its arguments are no proposal, or its reads are not its
tools' values), is a failed try on the request's record, and the next
delivery starts a fresh run, as does a run that answers without proposing. A store that
refuses a write while the call is filed spends no try: the delivery fails, counted by
Grind, and the next delivery files the same run
([ADR 0053](../../docs/adr/0053-spend-a-failure-budget-as-the-expectations-tries.md)). The request's
expectation allows twenty tries by default (`Settings.tries`), so a request can cost up to that many agent
runs, steerable by its text; the last failure gives the request up, an agent job that
ends for good abandons it, and a request with no payout at its deadline lapses through
the record's own wake-up. The seller is told at once that no payout could be proposed,
or, at the deadline, that the request was not decided in time; nothing was paid. A payout carries its request's deadline, so finance
decides it within the earlier of that and the point's validity, by default the same
48 hours. A call is filed only when every read it carries is a value its tool returns
now; a run from before the reads returned plain values is retried in a fresh run. An amount to pay is
above zero wherever it is written: the proposal, the payout and a correction hold a
`domain.Cents`, and the instruction and reservation tables check it; the application
refuses to start while a stored payout, instruction, reservation or posting holds an
amount of zero or less, naming each, until an operator repairs them. A versioned policy lets a small
payout the seller's dispute won, asking no more than that dispute owes, proceed after an undo window stated in the policy rule,
during which finance may withdraw it; asks someone in finance other than the
person who asked for the rest; asks two from finance from 500.00, and after an hour two
from finance or one from the head of finance; and consults a second point, `risk`, for a
seller with recent chargebacks. Suspending a seller's account supersedes every payout to
them not yet released: expected, waiting for finance, or held. A release check compares the amount with the seller's
balance and records the balance it compared.
Finance decides from its own assistant through three typed MCP tools served by Relay
behind Hellhound bearer verification; the card they open is `decisions/view`'s
document, served with its own codec. The released payout runs as a durable Saga
(reserve, pay, post) delivered by Grind, and the provider's answer is reported to the
record. A fresh follow-on agent run then reads the world as it is, with what really
happened in its prompt, and the seller hears its reply only when it matches the record. A
payout superseded before the agent proposed is not filed: its agent is not driven, or,
if it was already working, its proposal is refused and its run has already ended; the
seller is told it was stopped.

The model is a scripted Fabric model and the payment provider is a scripted actor,
both in process. The decision record (`decisions_postgres`), Grind, Saga and Fabric
(`fabric_postgres`) share one PostgreSQL pool the application owns; `decisions_fabric`
joins the agent's run to the record.

## Run

From this directory, inside the Oversight shell:

```sh
../scripts/with-postgres.sh gleam test
../scripts/with-postgres.sh gleam run
```

`gleam run` walks Dora's payout from her request to the provider's receipt and prints
the card as finance sees it. The tests cover the failure paths: a request's agent job
driven twice at once and the request submitted again, admitting one payout, two validators approving at once, a card shown before a correction, a worker
killed after the provider answered, a guard that lost its connection at a hold's
wake-up, a restart after a wake-up's job was lost, a restart with an escalation
pending, a provider that times out, withdrawing during the hold and after it, a
suspension before and after the agent proposed, a failed agent run retried under the
same record, a request named like another request's retry, a handed-over run that takes
no turn before the decision, a follow-on model that proposes again, a job killed
between the handover and the filing, a settlement notice delivered twice, a dispute
read again after it changed, answered from the first read, a call whose run holds one
dispute at two contents, a call that is not a payout and a run whose reads are
envelopes, each kept as a failed attempt and followed by a fresh run that files,
evidence that cannot be kept, a request whose runs keep failing, lapsed at
its deadline after its job was spent or while it was still retried, reads about another order, which give the request no signal, a record
written before the reads were derived from the run, read beside a new one, a proposal
that names another order or another seller, never filed, a payout the earlier
recommender version filed, opened, exported and released only when it is for its
request, a proposal of zero or less, never filed, a correction to zero or less,
refused, a small proposal above what the dispute owes, which asks finance, a request
for another seller's order or an unknown one, refused, a stored request for another
seller's order, which gets no won-dispute signal, and a run that answers without
proposing, kept as a failed attempt.

The [composition contract](../../docs/design/design-layer.pdf) describes the
payout desk. [ADR 0039](../../docs/adr/0039-hand-the-payout-call-over-and-tell-it-in-a-follow-on-run.md)
records why the agent hands its call over and a follow-on run tells the outcome;
[ADR 0035](../../docs/adr/0035-answer-a-gated-agent-call-from-the-decision-point.md)
why the decision point, not Fabric's approval expiry, answers the agent's call;
[ADR 0040](../../docs/adr/0040-pin-integration-packages-to-their-release-tags.md)
which releases of the `decisions` packages it uses;
[ADR 0048](../../docs/adr/0048-derive-the-payout-desks-reads-from-the-run-record.md)
why the reads are derived from the run's record and every request ends by a
payout or at its deadline;
[ADR 0049](../../docs/adr/0049-write-a-payouts-seller-and-order-from-its-request.md)
why the proposal names no seller or order and the application writes them from
the request;
[ADR 0050](../../docs/adr/0050-hold-a-payouts-amount-above-zero-and-within-what-is-owed.md)
why an amount is above zero by its type and a small payout proceeds only within
what the dispute owes;
[ADR 0051](../../docs/adr/0051-take-a-payout-request-only-for-its-sellers-order.md)
why a request is taken only for its seller's order, who authenticates the
requester, and why a run that answers without proposing is a failed attempt; and
[ADR 0037](../../docs/adr/0037-expect-recommendations-at-admission-and-key-payouts-by-request.md)
why a payout is expected when its request is admitted and keyed by the request, why a
failed agent run is retried in a fresh run, and how a suspension supersedes it.
