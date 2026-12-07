# Take a payout request only for its seller's order

<a id="adr-0051"></a>

Recorded on 2026-12-06. Adds to how a payout request is admitted
([ADR 0037](0037-expect-recommendations-at-admission-and-key-payouts-by-request.md#adr-0037))
and to what counts as a failed attempt
([ADR 0048](0048-derive-the-payout-desks-reads-from-the-run-record.md#adr-0048));
both stand otherwise.

## Decision

- `app.request` takes a request only when its order exists and that order's
  seller is the request's seller. The check runs in the transaction that
  records the request, expects its payout and queues its agent, so a
  refusal records, expects and queues nothing. The read takes no lock and
  gives no isolation from other writers of the order; none is needed, since
  an order's seller does not change here.
- `app.request` returns `Result(Nil, jobs.NotRequested)`. The refusals are
  `IdTooLong`, `UnknownOrder(order)`, `OrderOfAnotherSeller(order, seller)`,
  `IdOfAnotherRequest(id)` and `Unsure(detail)`. `Unsure` is a store that failed, or a commit whose
  answer was lost, so the request may or may not be recorded; it says
  nothing about the request, and sending the same request again is safe,
  since a request is taken once per id. `jobs.describe_not_requested` gives
  each a sentence.
- A request is taken once per id. Sent again with the same seller, order,
  text and requester, it is taken again and changes nothing: its
  expectation, its deadline and its agent job stay as first written, so a
  node with a shorter `expected_for` cannot bring the deadline forward.
  Sent with the
  same id and any of them different, it is refused as `IdOfAnotherRequest`,
  whatever order it names: the id is compared before the order is checked.
  The request first taken stands.
- The signal that the seller won the dispute is reported only when the order
  the model read for the request is the request's seller's. A request row
  that names another seller's order, however it came to exist, gets no such
  signal, so the policy asks finance.
- A proposing run that ends with an answer and no handed-over proposal, for
  a request with no payout, is a failed attempt with the cause `Declined`
  and the answer's text. The job fails, and its next delivery starts a fresh
  run, as for a run that stopped. Such a run, or one that stopped, is
  recorded once however many deliveries race to record it: a delivery
  appends the attempt only while the record holds as many attempts as it
  read when it chose the run, under the key's lock.
- The application does not authenticate who asks. `app.request` is an
  in-process function: its caller must authenticate the requester and decide
  that they may ask for that seller. `requested_by` is recorded as given and
  is whom the desk keeps from deciding the payout.

## Rationale and consequences

- Before, a request named any seller and any order. The agent read that
  order's dispute, and the signals were computed from it for the request's
  seller. Dora's request about an order Erin sold, whose dispute Erin won,
  was a small payout whose dispute "the seller won": it proceeded with no
  person and paid Dora 40.00 on Erin's dispute.
  [ADR 0049](0049-write-a-payouts-seller-and-order-from-its-request.md#adr-0049)
  made the payout the request's; this makes the request one the marketplace
  can stand behind.
- The check belongs at admission because that is where the pair of seller
  and order is authored. Everything after it, the reads, the signals, the
  payout and the release check, takes the pair from the request.
- The signal's own check is a second enforcement of the same fact, for rows
  the admission did not write: a request recorded before this decision, or
  one written by other code. It costs one comparison on a read the
  recommendation already carries. It withholds a signal and refuses nothing,
  so such a request still reaches finance, whose card shows the order with
  its seller.
- A request sent again under a taken id used to be answered `Ok(Nil)`
  whatever it named, while the request first taken under that id was the
  one processed: a caller that reused an id for another order or seller
  believed that request was taken. Comparing with the stored request costs
  one read, only when the id was already taken.
- An order's seller is read once, at admission. An order that changes seller
  afterwards is not followed; the marketplace here never changes one.
- A typed refusal, where `app.request` returned text before, lets a caller
  tell a request it should not repeat (`UnknownOrder`,
  `OrderOfAnotherSeller`, `IdTooLong`) from one it may (`Unsure`)
  without reading a sentence.
- A run that answered without proposing used to complete its job: the
  record stayed expected with nothing on it, the review showed a request
  still being worked, and the seller heard nothing until the deadline. A
  model whose proposal Fabric refuses, for an amount of zero or a field the
  definition does not have, ends this way. As a failed attempt it is
  counted, shown in the review with its answer, and retried in a fresh run;
  the deadline still ends a request whose every run answers so. The
  model's answer is not sent to the seller: it claims nothing the record
  holds.
- The retry has a cost. Each failed attempt is a fresh run of up to six
  model turns, and the agent job makes up to twenty attempts, so one
  request can cost up to twenty model runs before Grind fails the job, or
  fewer if its deadline ends it first. The request's text is in the
  model's prompt, so whoever writes it can steer the model to answer
  instead of proposing and spend that much. The bound is the job's attempt
  limit and the deadline; nothing here limits it per requester.
- Deliveries of one agent job can run at once (a replay after a lost
  lease, or a caller delivering it by hand). Each read the same count and
  found the same answered run, and each appended a failure: four racing
  deliveries took the record from one attempt to five, each attempt
  numbering a run that was never driven. Comparing the count in the
  appending transaction is simpler than keying the attempt by run, and as
  race-free, since the count and the run's number are the same fact.
- The job treats an answered proposing run as nothing to admit only when
  the request already has its payout, which a run that handed its proposal
  over filed.
- Authentication is left to the caller because the application has no
  session with a requester: its only authenticated surface is the desk's
  MCP endpoint, for finance. A caller that passes another person's name as
  `requested_by` could have that person kept from deciding and decide
  itself, so the caller must take it from the identity it authenticated.
- `intake_test.gleam` holds the evidence.
