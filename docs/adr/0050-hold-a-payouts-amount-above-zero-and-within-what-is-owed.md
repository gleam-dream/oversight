# Hold a payout's amount above zero, and let it proceed only within what is owed

<a id="adr-0050"></a>

Recorded on 2026-12-06. Decides what
[ADR 0049](0049-write-a-payouts-seller-and-order-from-its-request.md#adr-0049)
left open about the amount; the proposal's shape, the request-written seller
and order and the release check stand.

## Decision

- An amount to pay is a `domain.Cents`: an integer of cents above zero,
  built only by `domain.cents`. The proposal, the payout and a correction
  hold one, so none of them can hold zero or less. On the wire it is the
  integer `amount_cents` it always was, and its JSON Schema states a minimum
  of 1.
- A proposal of zero or less is refused by Fabric as invalid arguments,
  before the policy sees the call. `decide_payout` refuses a correction to
  zero or less and records nothing. A candidate replayed in review that
  would propose zero or less declines instead.
- The `instructions` and `reservations` tables check `amount_cents > 0`. The
  check is added by the start-up migration, once, as `NOT VALID`.
- The application refuses to start while any stored amount is zero or less:
  a payout whose record holds one (its proposal or a correction), an
  instruction, a reservation or a posting. Start-up names each and stops
  before any job runs, until an operator repairs them. The read paths stay
  strict and decode no such amount.
- The payout point has a signal, `exceeds_owed`: the proposed amount is more
  than the `seller_owed_cents` of the dispute the model received for the
  request's order. The application computes it from the same derived reads
  as the other signals. Without that dispute read there is no signal.
- Policy version 2: a payout below 50.00 whose dispute the seller won
  proceeds by itself only when `exceeds_owed` is false. One that asks more,
  or carries no such signal, asks finance. Finance may still pay more by
  correcting.
- The recommender is version 4: the proposal's definition now states the
  minimum.

## Rationale and consequences

- Before, the amount was any integer. A proposal of -50.00 on a won dispute
  was below 50.00, so it proceeded with no person; the balance covered it,
  the reservation lowered `reserved_cents`, the provider was asked to pay
  -50.00, and the posting raised the seller's balance by 50.00. The seller
  was told "we paid you -50.00". Zero went the same way. Nothing in the
  proposal, the payout, the correction or the tables refused it.
- A type, not a check at one boundary, because the amount is written in
  three places by three authors (the model, finance, a replayed candidate)
  and read in five (the policy's fact, the release check, the instruction,
  the reservation, what the seller is told). A value built only through
  `domain.cents` needs no check at any of them, and a new writer cannot
  forget one. The table checks are for what bypasses the type: a row
  written by other code or by hand.
- The bound by what is owed is a signal and a policy rule, not a refusal.
  The dispute the model read is evidence about the payout, like who won it;
  finance may have a reason to pay more, and a rule is where the application
  already says what needs a person. A hard refusal would also have to
  decide what to do when the dispute was not read, which the policy already
  answers: no signal, ask finance.
- This also bounds what a requester can steer. The request's text is in the
  model's prompt, so whoever writes it can ask for an amount. Under version
  1 any amount below 50.00 on a won dispute needed no person. Under version
  2 only an amount up to what the dispute owes does; the requester still
  chooses within that.
- Stored payouts keep their output as written. One with an amount above
  zero decodes, opens, exports and replays as before. One with zero or less,
  which the application accepted until now, does not decode, and one such
  record would fail every read that lists records: the review
  (`review.records`) and finance's `payout_queue`. A held reservation of
  zero or less can be neither posted nor released, since PostgreSQL
  enforces the check on every update of a row, an earlier one included: the
  reservation stays held for good, and its negative amount inflates the
  seller's available balance. The job that would release it does not
  bring it back, whether it gives up or keeps retrying.
  A released payout of zero or less has already changed a balance.
- So the application refuses to start on such data, rather than start and
  fail on it piece by piece. Decoding leniently on the read paths was not
  chosen: it would carry an amount the type says cannot exist into the
  card, the review and the release check. Rewriting the records at start-up
  was not chosen either: the record is `decisions`' and its entries are not
  rewritten, and what a negative payout that was paid should become is a
  person's judgment about money. The check reads every payout's entries
  once per start; none can be created any more.
- `NOT VALID` means the migration does not fail on the rows already there,
  so the start-up check, not the migration, is what names them.
- Policy versions already published stay as they are, and a payout held
  under version 1 keeps its window. Occurrences filed before the signal
  existed carry none; a rule that reads it does not apply to them.
- A version 3 run that handed over a proposal above zero and is filed after
  the deployment is filed as before. One that handed over zero or less is a
  failed attempt (`Undecodable`) followed by a fresh run.
- `amount_test.gleam` and `policy_test.gleam` hold the evidence; the
  start-up refusal is `a_stored_amount_of_zero_or_less_refuses_to_start_test`.
- Not decided here: an upper bound on a correction, and whether the dispute
  a payout was computed from is still the dispute when it is released. The
  card flags an input that changed since it was read.
