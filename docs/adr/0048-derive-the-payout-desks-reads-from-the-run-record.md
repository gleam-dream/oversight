# Derive the payout desk's reads from the run's record

<a id="adr-0048"></a>

Recorded on 2026-12-05. Supersedes how the payout desk reports the reads its
agent's model received, and the wording of
[ADR 0033](0033-compose-decision-points-through-three-applications.md#adr-0033)
that no `decisions` package depends on Fabric, and the expectation without a
deadline of ADR 0037; the handover, the request-keyed record, the retry of a
failed run in a fresh one, the follow-on run and what the seller hears stand
([ADR 0037](0037-expect-recommendations-at-admission-and-key-payouts-by-request.md#adr-0037),
[ADR 0039](0039-hand-the-payout-call-over-and-tell-it-in-a-follow-on-run.md#adr-0039),
[ADR 0046](0046-start-the-payout-follow-on-run-fresh-from-the-world-as-it-is.md#adr-0046)).

## Decision

- The payout agent's three reads are declared with Fabric's `tool.read` and
  return the marketplace's value as it is. Within one run Fabric answers a
  repeated question from its first result, so one run reads one world.
- The tools capture nothing. When a run has handed its proposal over, the
  admitting job derives the reads the model received from the finished run's
  record with the `decisions_fabric` package, pinned by its release tag
  ([ADR 0040](0040-pin-integration-packages-to-their-release-tags.md#adr-0040)).
  In the one transaction that files the call, the package keeps each read's
  content as evidence in the application's evidence table and the application
  recommends the payout with those reads.
- The signals are computed from the same reads the recommendation carries,
  each with its content: the dispute read for the request's order and the
  history read for its seller.
- A read is named by its tool and by its question as canonical JSON
  (`{"order":"O-7001"}`), as the package names it.
- A handed-over call the package says to record as a failure is a failed
  attempt like a run that stopped: one whose arguments the payout point does
  not decode (`Undecodable`), or one whose run holds two contents for one read
  (`Contradicted`). The record keeps it once, in the admitting transaction,
  with the call as its trigger, and the job fails. The next delivery counts
  the request's attempts and starts its next run, so a run with an attempt on
  the record is never driven or admitted again. No attempt ends a request.
- A request's payout is expected until a deadline (`decisions.expect_until`),
  48 hours after the request by default (`Settings.expected_for`). A record
  with no payout by then lapses when its wake-up is delivered, and the
  settlement follower tells the seller that nothing was paid, whatever became
  of the agent job. A payout proposed in time carries that deadline too:
  finance decides it within the earlier of the request's deadline and the
  point's validity.
- A handed-over call is filed only when every read its recommendation would
  carry is a value its tool returns now (`domain.readable`). Otherwise it is
  a failed attempt with the cause `ReadFailed` naming the read, and holds the
  reads as the run recorded them. This is what becomes of a run that handed
  its call over before this change and was not yet filed: its read results
  are envelopes.
- The review's summary lists each request with no payout: how many attempts
  failed, why the last did, and what ended it, if anything did.
- Records written before this named a read by a bare id, the order or the
  seller, and stay as they are. The card and the export resolve a reference as
  it was recorded; a replay asks by the canonical argument and falls back to
  the bare id; and the card's check of what an input is now derives the id
  from either.

## Rationale and consequences

- The rule and its reasons are the decisions repository's
  [ADR 0091](https://github.com/gleam-dream/decisions/blob/main/docs/adr/0091-a-fabric-runs-reads-are-derived-from-its-record.md):
  the run's record already holds every call with its arguments and the result
  the model received, so a second account of the reads, written by the tools,
  can disagree with it.
- Before, each read tool captured its content as evidence inside the tool and
  wrapped its result in an envelope naming that evidence, and the application
  folded the envelopes into reads itself. A read whose tool crashed after
  capturing left evidence nothing referred to, and the model saw the envelope,
  not the value.
- A call whose arguments did not decode used to fail its job with nothing
  recorded: Grind retried it twenty times and the request stayed expected.
  Recording it as a failed attempt, and retrying in a fresh run, closes that.
  Fabric refuses arguments a tool's definition does not decode before its
  policy sees the call, so this
  is reached only when the definition that handed the call over differs from
  the payout point's codec at filing, such as across a deployment.
- With `tool.read`, a contradiction is reached only through a run a Fabric 0.7
  node touched, a reconciliation followed by a fresh result, or a tool not
  declared a read. `reads_test.gleam` produces it with an agent whose dispute
  read is bound with `tool.bind`.
- Both causes are cured by a fresh run with the deployed agent, and the
  library classes `Undecodable` as retryable (`model.retryable`). An earlier
  draft kept such a call as final for its request: the job succeeded, the
  record stayed expected for ever, the seller was told nothing and the review
  showed the request like one still being worked. An expectation has two
  endings in `decisions`, a recommendation or its deadline, and a failed
  attempt is neither; so the request is retried, and the deadline is what
  ends one whose runs keep failing.
- Grind gives the agent job twenty attempts, 200 ms apart, so a request whose
  every run fails normally spends them within seconds. Grind then fails the
  job for good and nothing delivers it again; the record stays expected, with
  its twenty attempts, until its deadline. Only a deadline that passes while
  the job is still being retried is followed by a delivery, which finds the
  record ended and completes the job without a run. Either way the record
  ends at the deadline, by the wake-up `decisions_postgres` delivers and
  sweeps for, not by the agent job.
- The request's deadline is also the payout's. The default is the point's
  validity, 48 hours, counted from the request, where the validity alone
  counted from the proposal; the agent proposes within seconds, so the time
  finance has is practically what it was. A deadline set shorter than the
  validity shortens it.
- `decisions_fabric` 0.2.0 keeps a `Succeeded` read as the run recorded it,
  whatever the tool's output codec reads today; 0.1.0 dropped a read the
  deployed codec did not decode, and would have filed a run from before this
  change with no reads. Kept as recorded, an envelope is still not something
  the signals can be read from: a payout filed with it would report no signal
  for a dispute its model did read, which the policy cannot tell from a
  dispute never read. Reading the envelope's inner value instead would put
  the envelope's text on the record as the read's content and digest, a third
  shape for every later reader. Refusing to file costs each request in
  flight at the deployment one more agent run, by the path a failed attempt
  already takes, and every filed payout's reads are then values its own tools
  return.
- The check reads the contents back from the evidence table in the filing
  transaction, where the package has just kept them: the package gives the
  contents to the function that computes the signals, which cannot refuse.
- Evidence is now written when the call is filed, not when the tool reads. A
  run that never hands a call over keeps no evidence; its reads remain in
  Fabric's record while Fabric retains the run.
- The follow-on run's reads are no longer captured as evidence. Nothing on
  the record referred to them.
- `generations_test.gleam` holds a record written the earlier way beside a
  new one: both export, both replay under a stricter candidate, and the card's
  change check flags a revised dispute on both.
