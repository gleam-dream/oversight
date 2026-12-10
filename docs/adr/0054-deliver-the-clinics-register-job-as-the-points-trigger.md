# Deliver the clinic's register job as the point's trigger

<a id="adr-0054"></a>

Recorded on 2026-12-10. Moves `moderation_desk`, `clinic_registration` and
`payout_desk` to decisions 0.7, and moves the clinic's register job onto
`decisions_postgres/trigger`. Replaces what
[ADR 0053](0053-spend-a-failure-budget-as-the-expectations-tries.md#adr-0053)
did not adopt for the clinic, and how the clinic's register job ends its
key; ADR 0053 stands otherwise.

## Decision

- `clinic_registration` admits a message's trigger with `trigger.submit`,
  naming the job `register:` with the bounded message id and carrying the
  key's correlation, and delivers it with `trigger.worker`. The trigger owns
  the job's ending: on its last counted attempt, when set aside, at its
  snooze limit, or with its lease replays used up (then in Grind's
  settlement transaction), it abandons the key with the reason. The
  clinic's own job-ending and abandon code is gone.
- The clinic's budgets are the trigger's settings: a failed try is
  delivered again after `retry_after` (`with_backoff`), the job gets 5
  counted attempts (`refusal_attempts`), each retried after `retry_after`,
  a snooze limit of 100 (`max_tries`) and 5 lease replays. The job runs in
  the `clinic` queue.
- The application observes each delivery (`observe`): `Made` emits
  `recommended` with the occurrence's status and policy version, and a
  `Tried` whose try failed or gave up emits `attempt_failed` with the
  try's number and whether another follows.
- `moderation_desk` reports its recommendation from `Made` rather than a
  subject its try reported through. `payout_desk` keeps settling in the
  evidence transaction and does not use `decisions.work`; only its
  dependencies changed.

## Rationale and consequences

- **Why now.** ADR 0053 kept the clinic's own job because the trigger gave
  the application no standing back, no job id or correlation, and no wait
  of its own. decisions 0.7 adds each
  ([decisions ADR-0102](https://github.com/gleam-dream/decisions/blob/main/docs/adr/0102-work-says-whether-it-tried-and-a-trigger-is-observed.md)),
  and one implementation of job ending is less to get wrong than two.
- **What changed in behavior.**
  - A message that is not kept is abandoned by its try (`Abandon`), and the
    job ends done instead of discarded; the abandon reason is
    `no message <id>`, not prefixed `the register job ended:`.
  - A message the store fails to read is a failed try, spending one of the
    message's tries, instead of a counted attempt.
  - A contended store snoozes the job (the trigger's `Redeliver`, after 2
    seconds) instead of spending a counted attempt; a refusal no delivery
    changes sets the job aside and abandons the key, and one that is done
    ends the job succeeded. Contention snoozes count against the same
    snooze limit as failed tries (Grind's ceiling is one above it, 101):
    a message with 100 tries whose store is contended twice after 99
    failed tries reaches the limit before its last try, and its key is set
    aside (abandoned) instead of given up. Failed tries alone never reach
    it.
  - The register job completes with the output `recommended` for a
    recommended message, rather than the occurrence's status.
  - The events are best-effort: the trigger's observer runs after the
    settlement commits, so an event can be lost with its node, and an
    observer that raises never changes the job.
- **What did not change.** The occurrence keys, admission in one
  transaction with the supersession, `retry_after`, the tries, the snooze
  limit's value and the `recommended` event's once-only emission.
- The tests hold the evidence:
  `a_redelivery_after_the_recommendation_reports_nothing_again_test`,
  `two_deliveries_of_the_registration_job_make_one_occurrence_test`,
  `a_register_job_without_its_message_abandons_its_key_test` (renamed from
  `a_discarded_register_job_abandons_its_key_test`),
  `a_message_that_lapses_leaves_the_pending_list_test` and
  `a_message_delivered_twice_at_once_admits_one_registration_test`.
