# Take one live payout request per order

<a id="adr-0052"></a>

Recorded on 2026-12-06. Adds to how a payout request is admitted
([ADR 0051](0051-take-a-payout-request-only-for-its-sellers-order.md#adr-0051))
and to the bound on what a payout asks
([ADR 0050](0050-hold-a-payouts-amount-above-zero-and-within-what-is-owed.md#adr-0050));
both stand otherwise.

## Decision

- A request holds its order from the transaction that takes it until it
  ends unpaid. While one request holds an order, `app.request` refuses
  another request for that order as `OrderAlreadyRequested(order)`, in the
  transaction that would have recorded it, and records, expects and queues
  nothing for it.
- A request ends unpaid, and frees its order, when its payout settles
  without a release (rejected, expired, withdrawn or refused), when its
  record ends before the agent proposed (superseded, or its deadline
  passed), or when a released payout is reported not performed. Each frees
  the order in the transaction that records or follows that ending. A paid
  request holds its order for good.
- The rule is a partial unique index on the request's order over the
  requests that hold it, so two requests for one order sent at once cannot
  both be taken: the second waits for the first's transaction and is then
  refused. A request sent again under its own id is taken again, as
  before, and is not refused for its own order.
- A `requests` table made before this decision gets the column at start-up,
  and each request whose seller was told it ended unpaid gives its order
  up there.

## Rationale and consequences

- A won dispute owes its seller once, but `exceeds_owed` compares each
  payout alone with `seller_owed_cents`. Two requests for one order each
  asked for the 40.00 owed, each was within what was owed, and each
  proceeded by policy: 80.00 went out for 40.00 owed. Comparing with the
  sum of earlier payouts would make the signal depend on every other
  request's state, and still let two in flight at once both pass. One
  request per order makes the comparison with what is owed the whole
  answer.
- A request that ended unpaid frees its order because the seller may ask
  again: a rejection for a reason finance names, or a deadline nobody met,
  is not a judgment that the dispute owes nothing.
- The index, and not a read before the insert, carries the rule, because a
  read under READ COMMITTED does not see a request another transaction has
  not committed yet: two intakes would each find the order free. The index
  makes PostgreSQL order them.
- An order is freed where the record's ending is written or followed, not
  where the seller is told, so the order is free even when the telling job
  fails for good.
- A released payout whose effect is still uncertain holds its order until
  reconciliation reports it, which may be paid.
- The start-up step frees only requests whose unpaid ending was told. If two
  requests still hold one order after it, as two open at the upgrade, or
  two paid on one dispute before this decision, would, the unique index
  cannot be created and the application does not start, naming the index;
  a person decides which request gives the order up.
- `one_request_test.gleam` holds the evidence.
