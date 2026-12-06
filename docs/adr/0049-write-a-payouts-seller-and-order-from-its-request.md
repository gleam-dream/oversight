# Write a payout's seller and order from its request

<a id="adr-0049"></a>

Recorded on 2026-12-06. Supersedes the shape of the payout agent's proposal;
the handover, the request-keyed record, the reads derived from the run and
the failed attempt followed by a fresh run stand
([ADR 0037](0037-expect-recommendations-at-admission-and-key-payouts-by-request.md#adr-0037),
[ADR 0039](0039-hand-the-payout-call-over-and-tell-it-in-a-follow-on-run.md#adr-0039),
[ADR 0048](0048-derive-the-payout-desks-reads-from-the-run-record.md#adr-0048)).

## Decision

- The payout agent's `propose_payout` takes an amount and a reason
  (`domain.Proposal`). It has no field for a seller or an order.
- The payout a handed-over call becomes is written by the application: the
  request's seller and order, the call's amount and reason
  (`domain.payout_for`, called from `agent.proposed`). The stored output
  type, `Payout`, is unchanged and still holds all four.
- The recommender is version 3. A changed tool definition is a changed
  recommender, as a changed script or prompt is.
- A call that names a seller or an order is not a proposal. Under the
  deployed definition Fabric refuses its arguments before the policy sees the
  call, so it is not handed over. One a version 2 run handed over before the
  deployment is a failed attempt with the cause `Undecodable`, and the
  request's next run, with the deployed agent, files the payout. This holds
  whichever seller and order the call names, the request's own included.
- The payout point's release check refuses a payout whose seller or order is
  not the request's in its context, before it compares the balance. It
  protects what the type does not: a payout filed by version 2 that names
  another order or seller and is still waiting, and a correction written
  past the desk's tools. `decide_payout` corrects the amount only.
- The desk tells finance before anyone approves: `payout_queue` marks a
  payout that is not for its request with the reason, and `open_payout` adds
  a text block with it beside the card's document, which stays
  `decisions/view`'s. Finance rejects such a payout; nothing else ends it
  before its deadline.
- Payouts already on the record keep their output as written, decode with
  the same codec, open on the card, export and replay. One that is for its
  request is released and paid as before.

## Rationale and consequences

- Before, the call's arguments were a whole `Payout`, and the application
  filed them as the output. The policy's signals are computed from the reads
  about the request's order and seller, the guard checks the request's
  seller, and the occurrence is keyed and told by the request; the
  instruction, the balance compared, the reservation and the provider's
  payment used the output's seller and order. A request about an order whose
  dispute the seller won could therefore file a small payout for another
  order, or to another seller, and the policy let it proceed with no person:
  the signals described one order and the money moved for another. Nothing
  between the handover and the provider compared the two.
- Comparing the call's seller and order with the request's and refusing a
  mismatch would have closed it too, and kept version 2's schema. It leaves
  two fields the model must fill with the only values that are accepted,
  which is a question the model can only get wrong; and every later reader of
  the call would have to know the check exists. With no field there is
  nothing to compare at filing, and the tool's schema says what the model
  decides: how much, and why.
- Nothing the application needs is lost. The request already names the
  seller and the order, the card shows the request and the payout that
  stands, and a replayed candidate (`review.stricter`) already built its
  payout from the request.
- A version 2 run that handed its call over and was not filed at the
  deployment costs its request one more agent run, by the path a failed
  attempt already takes, also when the call named the request's own seller
  and order. Accepting those calls would keep a second decoder for a shape no
  deployed agent sends, and a comparison at filing for it alone.
- A model that names a seller or an order under the deployed definition is
  told by Fabric that its arguments were refused. The scripted model then
  answers without proposing, its run completes, the agent job succeeds, and
  the request lapses at its deadline with nothing paid. A run that answers
  without proposing was not a failed attempt before this decision either.
- The release check reads the request named by the context's first
  reference in the releasing transaction. A context that names no request,
  or a request that is not stored, refuses the release; a database that does
  not answer is `Unsure`, as for the balance.
- A refused release rolls the approval back and keeps the payout waiting,
  as a release the balance does not cover does. For the balance that is
  right, since the balance can change; a payout that is not for its request
  never becomes one, so every approval would fail the same way until the
  deadline and the seller would hear "expired". No new ending was added for
  it: the same reason the release check refuses with is shown on the queue
  and the card, finance rejects, and the seller is told the payout was
  rejected with finance's reason.
- `proposal_test.gleam` holds the evidence: a version 2 run that proposes
  for another order, and one for another seller, on a request whose signals
  let a small payout proceed, end with one payout for the request's order
  and seller, paid once from the request's seller; a model naming them under
  the deployed definition files nothing; and two payouts filed by version 2
  open on the card and export, of which the one for its request is paid and
  the other is refused at release.
- Not decided here: the amount. A proposal may ask any integer amount; the
  policy's thresholds read it, and the release check compares it with the
  balance, but nothing compares it with what the dispute the model read
  owes, or refuses an amount of zero or less. Nor does anything check that
  the request's order is the request's seller's.
