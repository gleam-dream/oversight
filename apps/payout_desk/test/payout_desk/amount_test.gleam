//// The amount of a payout. It is more than zero wherever it is written: a
//// proposal, a payout and a correction hold a `domain.Cents`, whose codec
//// refuses zero and less, and the instruction and the reservation tables
//// check it. An amount of zero or less stored before stops the application
//// from starting until a person repairs it. How it compares with what the dispute owes is a signal the
//// policy reads: a small payout proceeds by itself only when it asks no
//// more than the dispute the model read says the seller is owed.

import decisions
import decisions/fact
import decisions/occurrence
import decisions/vocabulary
import decisions_postgres
import fabric
import fabric/run
import fabric/tool
import gleam/erlang/process
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/time/duration
import json/blueprint/codec
import payout_desk/agent.{Session} as payout_agent
import payout_desk/app.{type App}
import payout_desk/db
import payout_desk/desk_tools.{OpenRequest, VerdictRequest}
import payout_desk/domain
import payout_desk/provider
import payout_desk/world
import pog
import relay/client as mcp
import relay/content
import support

pub fn an_amount_to_pay_is_more_than_zero_test() {
  assert domain.cents(1) |> result.map(domain.cents_to_int) == Ok(1)
  assert result.is_error(domain.cents(0))
  assert result.is_error(domain.cents(-5000))

  // The proposal's schema tells the model, and its codec refuses the rest.
  let proposal = tool.input_codec(payout_agent.propose_definition())
  let assert Ok(schema) = codec.schema_json(proposal)
  assert string.contains(schema, "\"minimum\":1")
  let proposing = fn(amount) {
    codec.decode_json(
      proposal,
      "{\"amount_cents\":" <> amount <> ",\"reason\":\"dispute correction\"}",
    )
    |> result.map(fn(p: domain.Proposal) { domain.cents_to_int(p.amount_cents) })
    |> result.replace_error(Nil)
  }
  assert proposing("4000") == Ok(4000)
  assert proposing("0") == Error(Nil)
  assert proposing("-5000") == Error(Nil)

  // A payout as the record has always held it decodes when its amount is
  // more than zero, and only then.
  let stored = fn(amount) {
    codec.decode_json(
      domain.payout_codec(),
      "{\"seller\":\"dora\",\"order\":\"O-1\",\"amount_cents\":"
        <> amount
        <> ",\"reason\":\"dispute correction\"}",
    )
    |> result.map(fn(p: domain.Payout) { domain.cents_to_int(p.amount_cents) })
    |> result.replace_error(Nil)
  }
  assert stored("8000") == Ok(8000)
  assert stored("0") == Error(Nil)
  assert stored("-5000") == Error(Nil)
}

/// The request's run, whichever attempt handed over or answered first.
fn proposal_states(running: App, request: String) -> List(run.ActionState) {
  let session =
    Session(request:, seller: world.dora, db: running.db, settled: None)
  let assert Ok(handle) =
    fabric.open(
      running.deps.runs,
      running.deps.agent,
      session,
      payout_agent.run_id(request, 0),
    )
  let assert Ok(snapshot) = fabric.snapshot(handle)
  list.filter_map(snapshot.actions, fn(action) {
    case action.call.name == payout_agent.propose {
      True -> Ok(action.state)
      False -> Error(Nil)
    }
  })
}

/// A model proposes `cents`, zero or less, on a dispute the seller won,
/// which would let a small payout proceed with no person. Fabric refuses
/// the call's arguments, so nothing is handed over, filed, reserved or
/// paid; each run is a failed attempt, and the request ends at its
/// deadline.
fn a_proposal_of_is_never_filed(name: String, cents: Int) -> Nil {
  use running <- support.with_app(name, fn(s) {
    app.Settings(
      ..s,
      expected_for: duration.milliseconds(1500),
      script: payout_agent.Asks(cents:),
    )
  })
  let assert Ok(Nil) =
    world.disputed(
      running.db,
      order: "O-9701",
      status: domain.won_by_seller,
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let assert Ok(Nil) =
    app.request(
      running,
      world.request("r-a1", "O-9701"),
      requested_by: world.fiona,
    )
  let key = support.payout_key("r-a1")
  let assert Some(told) =
    support.told(running, decisions.key_to_string(key), 20_000)
  assert told.outcome == "expired"
  assert told.message
    == "Dora, your request was not decided in time; nothing was paid."
  let assert [run.InvalidArguments(_)] = proposal_states(running, "r-a1")
  let assert Ok(decisions.NotBegun(_)) =
    decisions_postgres.transaction(running.deps.pool, decisions.read_record(
      app.payout_desk(running),
      _,
      key:,
    ))
  assert db.occurrence_of(running.db, "r-a1") == Ok(None)
  assert db.balance(running.db, world.dora) == Ok(#(200_000, 0))
}

pub fn a_negative_proposal_is_never_filed_test() {
  a_proposal_of_is_never_filed("negative", -5000)
}

pub fn a_proposal_of_zero_is_never_filed_test() {
  a_proposal_of_is_never_filed("zero", 0)
}

fn text(blocks: List(content.ContentBlock)) -> String {
  list.filter_map(blocks, fn(block) {
    case block {
      content.TextContent(text:, ..) -> Ok(text)
      _ -> Error(Nil)
    }
  })
  |> string.join(" ")
}

/// Finance corrects a payout to zero, and to less than zero: the desk
/// refuses each, and the payout that stands is unchanged.
pub fn a_correction_to_zero_or_less_is_refused_test() {
  use running <- support.with_app("correction", fn(s) { s })
  let id = support.ask(running, "r-a2", "O-9702", "partial", 8000)
  let bia = support.desk(running, "bia")
  let assert Ok(mcp.Succeeded(card, _)) =
    mcp.call(bia, desk_tools.open_definition(), OpenRequest(id))
  let correcting = fn(amount) {
    let assert Ok(mcp.ToolFailed(said, _)) =
      mcp.call(
        bia,
        desk_tools.decide_definition(),
        VerdictRequest(
          id,
          card.seen,
          "correct",
          Some(amount),
          Some("fee"),
          None,
        ),
      )
    text(said)
  }
  assert correcting(0)
    == "a correction is refused: an amount to pay is more than zero, and this is 0.00"
  assert correcting(-5000)
    == "a correction is refused: an amount to pay is more than zero, and this is -50.00"
  let known = support.read(running, id)
  let assert occurrence.Awaiting(_) = known.status
  assert occurrence.standing(known).0.amount_cents == support.cents(8000)
  assert occurrence.verdicts(known) == []
}

/// The dispute the seller won owes 10.00, and the model proposes 49.99,
/// under the 50.00 below which a won dispute's payout proceeds by itself.
/// The signal says it asks more than is owed, so finance is asked.
pub fn a_small_proposal_above_what_the_dispute_owes_asks_finance_test() {
  use running <- support.with_app("above_owed", fn(s) {
    app.Settings(..s, script: payout_agent.Asks(cents: 4999))
  })
  let id = support.ask(running, "r-a3", "O-9703", domain.won_by_seller, 1000)
  let known = support.read(running, id)
  assert known.recommendation.output.amount_cents == support.cents(4999)
  assert fact.get(known.recommendation.signals, domain.dispute_for_seller())
    == Ok(True)
  assert fact.get(known.recommendation.signals, domain.exceeds_owed())
    == Ok(True)
  let assert occurrence.Awaiting(_) = known.status
  assert db.instructions_of(running.db, id) == Ok(0)
}

/// A proposal of exactly what the dispute owes, and one below it, proceed
/// by policy as before.
pub fn a_small_proposal_at_or_below_what_the_dispute_owes_proceeds_test() {
  let proceeds = fn(name, script, expected) {
    use running <- support.with_app(name, fn(s) { app.Settings(..s, script:) })
    let id = support.ask(running, "r-a4", "O-9704", domain.won_by_seller, 4000)
    let known = support.read(running, id)
    assert known.recommendation.output.amount_cents == support.cents(expected)
    assert fact.get(known.recommendation.signals, domain.exceeds_owed())
      == Ok(False)
    let assert occurrence.Held(..) = known.status
    let assert Some(told) = support.told(running, id, 20_000)
    assert told.outcome == "paid"
    assert db.balance(running.db, world.dora) == Ok(#(200_000 - expected, 0))
  }
  proceeds("at_owed", payout_agent.Careful, 4000)
  proceeds("below_owed", payout_agent.Asks(cents: 3000), 3000)
}

/// The instruction and the reservation tables refuse an amount of zero or
/// less, whatever wrote it.
pub fn the_tables_refuse_an_amount_of_zero_or_less_test() {
  use running <- support.with_app("checked_amount", fn(s) { s })
  let instruction = fn(key, amount_cents) {
    db.Instruction(
      release_key: key,
      occurrence: "occurrence-" <> key,
      seller: world.dora,
      order: "O-9705",
      amount_cents:,
    )
  }
  assert db.write_instruction(running.db, instruction("k-ok", 1)) == Ok(Nil)
  let assert Error(db.Query(_)) =
    db.write_instruction(running.db, instruction("k-zero", 0))
  let assert Error(db.Query(_)) =
    db.write_instruction(running.db, instruction("k-negative", -5000))
  assert db.reserve(running.db, instruction("k-ok", 1)) == Ok(Nil)
  let assert Error(db.Query(_)) =
    db.reserve(running.db, instruction("k-zero", 0))
  let assert Error(db.Query(_)) =
    db.reserve(running.db, instruction("k-negative", -5000))
  assert db.balance(running.db, world.dora) == Ok(#(200_000, 1))
}

fn exec(db: pog.Connection, sql: String) -> Nil {
  let assert Ok(_) = pog.query(sql) |> pog.execute(db)
  Nil
}

/// A connection to the application's schema while it is stopped.
fn operator(settings: app.Settings) -> pog.Connection {
  let name = process.new_name("payout_desk_operator")
  let assert Ok(config) = pog.url_config(name, settings.database_url)
  let assert Ok(_) =
    config
    |> pog.connection_parameter(
      "search_path",
      "\"" <> settings.schema <> "\",public",
    )
    |> pog.pool_size(1)
    |> pog.start
  pog.named_connection(name)
}

/// Rewrite the stored amount of every entry of `occurrence` from `from` to
/// `to`, as a record written before amounts were checked holds it. The
/// record's entries are append-only, so the rewrite sets that aside.
fn rewrite_payout(db: pog.Connection, occurrence: String, from: Int, to: Int) {
  exec(
    db,
    "ALTER TABLE decisions_entries DISABLE TRIGGER decisions_entries_append_only",
  )
  exec(db, "UPDATE decisions_entries SET event = regexp_replace(event,
       '\"amount_cents\": *" <> int.to_string(from) <> "\\M', '\"amount_cents\":" <> int.to_string(
    to,
  ) <> "', 'g')
     WHERE occurrence_id = '" <> occurrence <> "'")
  exec(
    db,
    "ALTER TABLE decisions_entries ENABLE TRIGGER decisions_entries_append_only",
  )
}

/// The application once accepted an amount of zero or less. A payout, an
/// instruction, a reservation and a posting stored then hold one, written
/// as they were before the tables checked it. The application refuses to
/// start, naming each, until a person repairs them; then it starts.
pub fn a_stored_amount_of_zero_or_less_refuses_to_start_test() {
  let settings = support.settings("stored_amounts")
  let first = support.start(settings)
  let assert Ok(Nil) =
    world.disputed(
      first.db,
      order: "O-9706",
      status: "partial",
      owed_cents: 4000,
      fee_cents: 1000,
    )
  let id =
    support.filed_before(
      first,
      world.request("r-a5", "O-9706"),
      domain.Payout(
        seller: world.dora,
        order: "O-9706",
        amount_cents: support.cents(1234),
        reason: "dispute correction",
      ),
      by: vocabulary.Agent(kind: "payout_support", version: "3"),
    )
  app.stop(first)

  let db = operator(settings)
  rewrite_payout(db, id, 1234, -1234)
  exec(
    db,
    "ALTER TABLE instructions DROP CONSTRAINT instructions_amount_is_positive",
  )
  exec(
    db,
    "ALTER TABLE reservations DROP CONSTRAINT reservations_amount_is_positive",
  )
  exec(
    db,
    "INSERT INTO instructions (release_key, occurrence, seller, order_id, amount_cents)
     VALUES ('k-negative', 'occurrence-k', 'dora', 'O-9706', -5000)",
  )
  exec(
    db,
    "INSERT INTO reservations (release_key, seller, amount_cents, state)
     VALUES ('k-negative', 'dora', -5000, 'held')",
  )
  exec(
    db,
    "INSERT INTO postings (release_key, seller, amount_cents, receipt)
     VALUES ('k-zero', 'dora', 0, 'receipt-0')",
  )
  assert app.start(settings)
    == Error(
      "stored amounts of zero or less; repair them before starting: instruction k-negative, payout "
      <> id
      <> ", posting k-zero, reservation k-negative",
    )

  rewrite_payout(db, id, -1234, 1234)
  exec(db, "DELETE FROM instructions WHERE release_key = 'k-negative'")
  exec(db, "DELETE FROM reservations WHERE release_key = 'k-negative'")
  exec(db, "DELETE FROM postings WHERE release_key = 'k-zero'")
  let assert Ok(second) = app.start(settings)
  assert support.read(second, id).recommendation.output.amount_cents
    == support.cents(1234)
  app.stop(second)
  provider.stop(settings.provider)
}
