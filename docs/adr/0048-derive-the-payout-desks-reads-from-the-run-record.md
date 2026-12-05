# Derive the payout desk's reads from the run's record

<a id="adr-0048"></a>

Recorded on 2026-12-05. Supersedes how the payout desk reports the reads its
agent's model received, and the wording of
[ADR 0033](0033-compose-decision-points-through-three-applications.md#adr-0033)
that no `decisions` package depends on Fabric; the handover, the request-keyed
record, the follow-on run and what the seller hears stand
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
- A handed-over call the package says to record as a failure is final for its
  run: one whose arguments the payout point does not decode (`Undecodable`),
  or one whose run holds two contents for one read (`Contradicted`). The
  record keeps it once as a failed attempt, in the admitting transaction; the
  job completes and the request is not driven again.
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
  Recording it as a failed attempt closes that. Fabric refuses arguments a
  tool's definition does not decode before its policy sees the call, so this
  is reached only when the definition that handed the call over differs from
  the payout point's codec at filing, such as across a deployment.
- With `tool.read`, a contradiction is reached only through a run a Fabric 0.7
  node touched, a reconciliation followed by a fresh result, or a tool not
  declared a read. `reads_test.gleam` produces it with an agent whose dispute
  read is bound with `tool.bind`.
- Evidence is now written when the call is filed, not when the tool reads. A
  run that never hands a call over keeps no evidence; its reads remain in
  Fabric's record while Fabric retains the run.
- The follow-on run's reads are no longer captured as evidence. Nothing on
  the record referred to them.
- `generations_test.gleam` holds a record written the earlier way beside a
  new one: both export, both replay under a stricter candidate, and the card's
  change check flags a revised dispute on both.
