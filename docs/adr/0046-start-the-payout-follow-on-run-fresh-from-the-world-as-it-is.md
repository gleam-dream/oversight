# Start the payout follow-on run fresh from the world as it is

<a id="adr-0046"></a>

Recorded on 2026-11-28. Supersedes the telling of
[ADR 0039](0039-hand-the-payout-call-over-and-tell-it-in-a-follow-on-run.md#adr-0039)
and the follow-on policy's "answers from the result"; the handover, the filing,
the follow-on run's identity and what the seller hears stand.

## Decision

- When a payout's occurrence settles, the `payout.tell` job starts a fresh
  follow-on run with `fabric.start`. Its prompt (`agent.follow_on_prompt`) is
  the request's prompt, read again from the application's tables, followed by
  the recorded outcome. It does not continue the handed-over run's history:
  the application no longer calls `fabric.handover_history` or
  `input.continuation`, and no longer opens the handed-over run to tell.
- The follow-on run reads the order, the dispute and the seller's history
  again, so it tells from the world as it is when the occurrence settles,
  not from the reads the waiting run made.
- The follow-on run's policy still denies a second `propose_payout` with
  "the payout is already decided"; a model that proposes again answers from
  that denial, which states no outcome, and the seller is told from the
  record.
- The handed-over run stays the occurrence's explanation (`RunAction`) and is
  never continued.

## Rationale and consequences

- This follows the ecosystem rule in the decisions repository's
  [ADR 0053](https://github.com/gleam-dream/decisions/blob/main/docs/adr/0053-a-follow-on-run-starts-fresh-from-the-world-as-it-is.md):
  a continued history carries every read the waiting run made, however stale,
  into the follow-on run, and an occurrence can wait for days.
- The follow-on run loses the waiting run's reasoning; the prompt's outcome and
  the occurrence's record carry what telling needs.
- Fabric runs stay in `fabric_postgres`: the handed-over run must stay readable
  as the occurrence's explanation while people decide and after, across
  restarts, and a telling delivered again must find its follow-on run on any
  node.
- `truth_test.gleam` revises the dispute while the record waits and shows the
  follow-on run starting from its own prompt with the recorded outcome, holding
  no proposal, and reading the revised dispute.
