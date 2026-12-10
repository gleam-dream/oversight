# Spend a failure budget as the expectation's tries

<a id="adr-0053"></a>

Recorded on 2026-12-10. Moves `moderation_desk`, `clinic_registration` and
`payout_desk` to decisions 0.6. Replaces how
[ADR 0036](0036-restart-the-in-memory-decision-store-empty.md#adr-0036) ends
a post whose classifier keeps raising, and how
[ADR 0037](0037-expect-recommendations-at-admission-and-key-payouts-by-request.md#adr-0037)
records the expectation, counts a payout's failed runs and refuses a late
recommendation; both stand otherwise.

## Decision

- Each application admits a trigger with an expectation that carries its
  deadline and its tries, in the transaction that admits the job that will
  try it:
  - `moderation_desk` through `decisions_otp/runtime.submit`, within 120
    minutes and 3 tries;
  - `clinic_registration` through `decisions.admit`, within
    `recommend_within` (30 minutes by default) and `tries` (4 by
    default);
  - `payout_desk` through `decisions.admit`, with the request's deadline as
    both `recommend_by` and `decided_by`, and `Settings.tries` tries (20 by
    default).
- A failure budget is the expectation's tries, not the queue's attempts. The
  record numbers each try and keeps one failure per number. A failed try
  with tries left is delivered again without counting an attempt: the
  moderation runtime backs off (`runtime.handled`), and the clinic's register
  job and the payout agent job snooze, the payout job after one second
  doubled for each failed try, at most 64. The queue's attempts count
  only a refusal worth backing off from, and for the payout agent job also
  a store or Fabric that fails or a run still working, retried after the
  same growing backoff (a moderation trigger also counts a crashed
  delivery; a Grind job's crashed delivery is replayed after its lease).
- At its last try each application gives the key up with that try's failure
  (`GaveUp`), and nothing is set aside:
  - `moderation_desk`: the post stays pending, and its next revision is what
    asks again. A payload that names no revision in the store answers
    `Abandon`. The followers treat a late recommendation after a give-up or
    an abandon as superseded, and one after a lapse
    (`occurrence.ended_before`) likewise.
  - `clinic_registration`: the message leaves `GET /pending`, as it does
    when its wake-up lapses it at `recommend_within`. A failure that
    another run of the same call cannot change gives up at once, whatever
    tries are left. A desk verb on a record that ended before it began
    answers `410` with a code for each ending.
  - `payout_desk`: the try's number names the run it drives, so each failed
    try leaves its run behind and the next try starts a fresh one. The
    settlement follower tells the seller at once that no payout could be
    proposed (`not_proposed`, apart from `expired` for a request whose
    deadline passed); the seller no longer waits for the deadline.
- The clinic's register job and the payout agent job end their key with
  them. When a job ends for good (its last counted attempt, a discard, or
  its lease replays used up, then in Grind's settlement transaction) it
  abandons the key with the reason, as `decisions_postgres/trigger` does
  for its jobs: the clinic's message leaves `GET /pending` at once, and the
  payout's seller is told at once that no payout could be proposed. Only a
  failed try snoozes either job, and the last try's failure ends the key
  instead. Each application refuses to start with more than 100 tries
  (`max_tries`), and that maximum is each job's snooze limit, so the limit
  never ends a key its tries would still try, even one admitted with more
  tries than a later deployment configures. The payout agent job gets the
  request's tries plus 20 counted attempts (`outage_attempts`), fixed at
  admission: a run still working at the drive's deadline may spend one in
  each try, and a store or Fabric outage still has twenty. Grind gives a
  job that fails or is discarded no transaction of its own, so an abandon
  the desk refuses there is added to the job's reason (and announced by
  the payout desk as `not_abandoned`), and a key still open lapses at its
  deadline. A key that was never expected has nothing to end, and its
  refusal is neither added nor announced.
- The settings these relations bound, which the design does not repeat:
  `max_tries` is 100 in both applications; the clinic's register job gets 5
  counted attempts for refusals (`refusal_attempts`); the payout agent job
  drives a run for at most 10 seconds per delivery, waits 1 second doubled
  per failure up to 64, gets 20 `outage_attempts` beyond one per try
  (about a quarter of an hour of trouble), and both jobs are replayed 5
  times after lease expiry.
- A late recommendation for a superseded key finds the key ended
  (`OnceEnded(Superseded)`) and writes nothing; `EndedBefore(cause)`
  replaces `SupersededBefore` and `DeadlinePassedBefore`.
- `payout_desk` settles the try with `decisions_fabric.outcome` in the
  transaction that keeps the run's evidence. The `risk` point records its
  rule's answer with `recommend_once` and a one-try expectation. A request
  id that holds U+0000 makes no key and is refused (`IdNotAKey`).
- `clinic_registration` and `payout_desk` move to `decisions_postgres` 0.7,
  a fresh baseline that reads no record an earlier release wrote
  ([decisions ADR-0097](https://github.com/gleam-dream/decisions/blob/main/docs/adr/0097-0-6-is-a-fresh-baseline-with-no-upgrade-path.md)).
  A deployment drains the earlier release and starts on a fresh schema.

## Rationale and consequences

- **Why the tries and not the queue's attempts.** Under 0.5 the record kept
  failed attempts and the queue counted them separately. The two could
  disagree: a worker killed after the record kept a failure and before the
  queue counted it left an attempt the queue never saw, and the payout desk
  had to compare counts under the key's lock to record a run's failure once.
  When the queue gave up, the record did not know: a moderation trigger was
  set aside while its record stayed expected, and a payout request whose
  agent job Grind had failed for good waited for its deadline before the
  seller was told. With the tries on the expectation, the record is the one
  counter, and the last failure ends it where every reader sees it.
- **Why a failed try is not a counted attempt.** A counted attempt would
  spend the queue's budget on failures the record already bounds, and a
  queue limit below the tries would end the job before the record does.
- **What was not adopted.** `clinic_registration` keeps its own register
  job rather than `decisions_postgres/trigger`. That worker answers the job
  itself and gives the application no standing back, so the clinic could not
  emit its own `recommended` event for the occurrence it began. The register
  job takes its try and settles it apart (`decisions.attempt`,
  `decisions.settle`), as `decisions.work` does, so that only the delivery
  whose try recommended emits the event, and a redelivery of a recommended
  key emits nothing; and
  `trigger.submit` takes no job id or correlation, which the clinic derives
  from the message. `payout_desk` does not use `decisions.work` either: it
  takes its try (`decisions.attempt`), drives the run outside any
  transaction, and settles the try in the transaction that keeps the run's
  evidence.
- **What did not change.** The occurrence keys, the admission order of
  [ADR 0037](0037-expect-recommendations-at-admission-and-key-payouts-by-request.md#adr-0037)
  and the empty-store restart of
  [ADR 0036](0036-restart-the-in-memory-decision-store-empty.md#adr-0036)
  stand. The moderation runtime still sets a trigger aside after 3 crashed
  or refused deliveries.
- The tests hold the evidence:
  `a_raising_classifier_is_given_up_after_three_tries_test`,
  `chaos_while_thousands_of_posts_move_test`,
  `every_try_failing_gives_up_with_the_attempts_on_the_record_test`,
  `a_message_that_lapses_leaves_the_pending_list_test`,
  `a_redelivery_after_the_recommendation_reports_nothing_again_test`,
  `a_late_recommendation_finds_the_key_ended_and_writes_nothing_test`,
  `a_request_whose_tries_are_spent_is_given_up_test`,
  `a_request_whose_job_ends_for_good_is_abandoned_test`,
  `a_discarded_agent_job_abandons_its_key_test` and
  `a_discarded_register_job_abandons_its_key_test`.
