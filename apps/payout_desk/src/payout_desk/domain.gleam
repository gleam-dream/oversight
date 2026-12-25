//// The marketplace's payout domain: the output of the `payout` decision
//// point, the facts its policy reads, the policy as data, the typed context
//// the model and the card both read, and what really happened to a payout,
//// told back to the agent and checked against what it tells the seller.
////
//// Everything here is pure. The boundaries (`agent`, `desk_tools`, `jobs`,
//// `workflow`, `db`) call it.
////
//// The agent's three reads are defined here (`order_read`, `dispute_read`,
//// `history_read`): the agent binds them, the admitting job lists them, and
//// the record names each read by its tool and by the argument
//// `decisions_fabric.argument` gives its question.

import decisions.{type Ordinary, type Point}
import decisions/ending
import decisions/fact
import decisions/model.{type Reader, type Sources}
import decisions/occurrence.{type Occurrence}
import decisions/policy.{
  type Policy, All, AnyoneHolding, Ask, Consult, Either, Never, Not, Proceed,
  Several, SomeoneElseHolding, When,
}
import decisions/vocabulary.{
  type Manifest, type Ref, ApproveRejectOrCorrect, NotPerformed, Performed,
  Uncertain,
}
import decisions/wire
import decisions_fabric
import fabric/tool
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import json/blueprint/codec.{type Codec}

// -- Money ------------------------------------------------------------------------

/// An amount in cents as the marketplace writes it: `"60.00"`.
pub fn money(cents: Int) -> String {
  let sign = case cents < 0 {
    True -> "-"
    False -> ""
  }
  let cents = int.absolute_value(cents)
  sign
  <> int.to_string(cents / 100)
  <> "."
  <> string.pad_start(int.to_string(cents % 100), 2, "0")
}

/// An amount to pay, in cents: always more than zero. Built only by
/// `cents`, so a proposal, a payout and a correction cannot hold zero or
/// less, and its codec refuses such a value in both directions. On the
/// wire it is the integer it always was.
pub opaque type Cents {
  Cents(Int)
}

/// The largest amount `Cents` holds: the largest integer JSON carries
/// exactly.
pub const max_cents = 9_007_199_254_740_991

/// `amount` as an amount to pay, refused unless it is more than zero.
pub fn cents(amount: Int) -> Result(Cents, String) {
  case amount > 0 && amount <= max_cents {
    True -> Ok(Cents(amount))
    False ->
      Error("an amount to pay is more than zero, and this is " <> money(amount))
  }
}

pub fn cents_to_int(amount: Cents) -> Int {
  let Cents(amount) = amount
  amount
}

/// The codec of an amount to pay: an integer from 1, with that bound in
/// its JSON Schema, so a model is told it and Fabric refuses a call below
/// it.
pub fn cents_codec() -> Codec(Cents) {
  codec.try_map(
    codec.integer_between(1, max_cents),
    decode: cents,
    encode: fn(amount) { Ok(cents_to_int(amount)) },
    placeholder: Cents(1),
  )
}

// -- The point's output -------------------------------------------------------------

/// A payout as the record holds it and finance may correct: pay
/// `amount_cents` to `seller` for `order`. The seller and the order are the
/// request's: the application writes them (`payout_for`), and no model
/// names them. The amount is more than zero (`Cents`).
pub type Payout {
  Payout(seller: String, order: String, amount_cents: Cents, reason: String)
}

pub fn payout_codec() -> Codec(Payout) {
  use <- codec.record
  use seller <- codec.field("seller", codec.string(), get: fn(p: Payout) {
    p.seller
  })
  use order <- codec.field("order", codec.string(), get: fn(p: Payout) {
    p.order
  })
  use amount_cents <- codec.field(
    "amount_cents",
    cents_codec(),
    get: fn(p: Payout) { p.amount_cents },
  )
  use reason <- codec.field("reason", codec.string(), get: fn(p: Payout) {
    p.reason
  })
  codec.build(fn(row) {
    Payout(
      seller: seller(row),
      order: order(row),
      amount_cents: amount_cents(row),
      reason: reason(row),
    )
  })
}

/// What the agent's model proposes about its request: an amount and why.
/// It holds no seller and no order, so a proposal cannot be for another
/// order or seller than the request the run was started for. The object is
/// closed: a call that names either does not decode.
pub type Proposal {
  Proposal(amount_cents: Cents, reason: String)
}

pub fn proposal_codec() -> Codec(Proposal) {
  use <- codec.record
  use amount_cents <- codec.field(
    "amount_cents",
    cents_codec(),
    get: fn(p: Proposal) { p.amount_cents },
  )
  use reason <- codec.field("reason", codec.string(), get: fn(p: Proposal) {
    p.reason
  })
  codec.build(fn(row) {
    Proposal(amount_cents: amount_cents(row), reason: reason(row))
  })
}

/// The payout a proposal about `request` asks for: the request's seller and
/// order, the proposal's amount and reason. The one place a proposed payout
/// gets its seller and order.
pub fn payout_for(request: Request, proposal: Proposal) -> Payout {
  Payout(
    seller: request.seller,
    order: request.order,
    amount_cents: proposal.amount_cents,
    reason: proposal.reason,
  )
}

/// Why `payout` is not for `request`, when its seller or its order is not
/// the request's. The release check refuses such a payout, and the desk
/// shows finance this reason on its card.
pub fn not_for(payout: Payout, request: Request) -> Option(String) {
  case payout.seller == request.seller && payout.order == request.order {
    True -> None
    False ->
      Some(
        "the payout is for order "
        <> payout.order
        <> " of seller "
        <> payout.seller
        <> ", and its request for order "
        <> request.order
        <> " of seller "
        <> request.seller,
      )
  }
}

/// What the consulted `risk` point answers about a seller.
pub type Risk {
  Risk(level: String, reason: String)
}

pub fn risk_codec() -> Codec(Risk) {
  use <- codec.record
  use level <- codec.field("level", codec.string(), get: fn(r: Risk) { r.level })
  use reason <- codec.field("reason", codec.string(), get: fn(r: Risk) {
    r.reason
  })
  codec.build(fn(row) { Risk(level: level(row), reason: reason(row)) })
}

// -- Facts ------------------------------------------------------------------------------

/// The payout's amount in currency units, computed from the output.
pub fn amount() -> fact.Key(Float) {
  fact.number("amount")
}

/// The dispute the model read was resolved in the seller's favour. The
/// application computes it from the dispute record the model received.
pub fn dispute_for_seller() -> fact.Key(Bool) {
  fact.flag("dispute_for_seller")
}

/// The payout asks more than the dispute the model read for the request's
/// order says the seller is still owed. The application computes it from
/// the proposed amount and that dispute record.
pub fn exceeds_owed() -> fact.Key(Bool) {
  fact.flag("exceeds_owed")
}

/// The payout history the model read shows a chargeback in the last 90 days.
pub fn recent_chargeback() -> fact.Key(Bool) {
  fact.flag("recent_chargeback")
}

/// What the consulted `risk` point answered: `"low"` or `"high"`.
pub fn risk_level() -> fact.Key(String) {
  fact.text("risk")
}

pub const payout_point_name = "payout"

pub const risk_point_name = "risk"

/// The decision sets the application gives its staff.
pub const finance = "finance"

pub const head_of_finance = "head_of_finance"

/// The output's codec as the decision record keeps it.
pub fn payout_record_codec() -> wire.Codec(Payout) {
  wire.codec(payout_codec())
}

/// The event that makes every pending payout to a seller stale: their
/// account was suspended for review.
pub const seller_suspended = "seller_suspended"

/// The `payout` point. Finance may approve, reject or correct, and finance
/// may withdraw a payout during the hold the policy gave it (the hold
/// itself is the policy's, `payout_policy`); a payout a person approved is
/// released at once. `validity` is how long a payout may wait for its
/// verdicts. A suspended seller's pending payouts, held ones included, are
/// superseded.
pub fn payout_point(validity validity: Duration) -> Point(Payout, Ordinary) {
  decisions.point(payout_point_name, payout_record_codec())
  |> decisions.allowing(ApproveRejectOrCorrect)
  |> decisions.fact(amount(), fn(payout: Payout) {
    int.to_float(cents_to_int(payout.amount_cents)) /. 100.0
  })
  |> decisions.signal(dispute_for_seller())
  |> decisions.signal(exceeds_owed())
  |> decisions.signal(recent_chargeback())
  |> decisions.answer(risk_level(), from: risk_point_name)
  |> decisions.withdrawn_by(finance)
  |> decisions.superseded_by(seller_suspended)
  |> decisions.valid_for(validity)
}

/// The `risk` point: a rule answers, and its settlement informs the payout
/// that consulted it.
pub fn risk_point() -> Point(Risk, Ordinary) {
  decisions.point(risk_point_name, wire.codec(risk_codec()))
}

/// Below this a payout whose dispute the seller won proceeds by itself.
pub const small_below_cents = 5000

/// From this a payout needs two approvals from finance, or, after an hour,
/// one from the head of finance.
pub const large_from_cents = 50_000

/// After this many minutes unanswered, the head of finance may approve a
/// large payout alone.
pub const escalate_after_minutes = 60

/// The version the application publishes the payout policy at. Version 2
/// lets a small payout proceed only when it asks no more than the dispute
/// owes; version 1 did not compare them.
pub const payout_policy_version = 2

/// The payout policy as data, at `version`, with `hold` as the undo window
/// of the payouts it lets proceed:
///
/// 1. A seller with a recent chargeback is assessed by `risk` first.
/// 2. A high risk needs two approvals from finance.
/// 3. A large payout unanswered for an hour needs two approvals from
///    finance, neither of them whoever asked, or one from the head of
///    finance.
/// 4. A large payout needs two approvals from finance, neither of them
///    whoever asked.
/// 5. A small payout whose dispute the seller won, and which asks no more
///    than that dispute owes, proceeds, and waits out `hold`, during which
///    finance may withdraw it. Without the signal that it asks no more,
///    this rule does not apply.
/// 6. Anything else needs one approval from finance, never from whoever
///    asked.
pub fn payout_policy(version version: Int, hold hold: Duration) -> Policy {
  let large = policy.at_least(amount(), int.to_float(large_from_cents) /. 100.0)
  let small = policy.below(amount(), int.to_float(small_below_cents) /. 100.0)
  let assert Ok(policy) =
    policy.new(
      version:,
      rules: [
        When(
          All([
            policy.is(recent_chargeback(), True),
            Not(policy.known(risk_level())),
          ]),
          Consult(risk_point_name),
        ),
        // Without a risk answer there is nothing to read: no consult was
        // needed, so the rule does not apply.
        When(
          All([policy.known(risk_level()), policy.is(risk_level(), "high")]),
          Ask(Several(2, SomeoneElseHolding(finance))),
        ),
        When(
          All([large, policy.waited(escalate_after_minutes)]),
          Ask(
            Either([
              Several(2, SomeoneElseHolding(finance)),
              AnyoneHolding(head_of_finance),
            ]),
          ),
        ),
        When(large, Ask(Several(2, SomeoneElseHolding(finance)))),
        When(
          All([
            small,
            policy.is(dispute_for_seller(), True),
            policy.is(exceeds_owed(), False),
          ]),
          Proceed(sample: Never, hold: Some(hold)),
        ),
      ],
      otherwise: SomeoneElseHolding(finance),
    )
  policy
}

/// The risk point lets its rule's answer through. Only a rule answers it,
/// so its default, which no reading reaches, asks finance.
pub fn risk_policy() -> Policy {
  let assert Ok(policy) =
    policy.new(
      version: 1,
      rules: [When(policy.Always, Proceed(sample: Never, hold: None))],
      otherwise: AnyoneHolding(finance),
    )
  policy
}

/// The risk rule: two or more chargebacks in 90 days is high.
pub fn assess_risk(chargebacks_90_days: Int) -> Risk {
  case chargebacks_90_days >= 2 {
    True ->
      Risk(
        level: "high",
        reason: int.to_string(chargebacks_90_days) <> " chargebacks in 90 days",
      )
    False ->
      Risk(
        level: "low",
        reason: int.to_string(chargebacks_90_days) <> " chargeback in 90 days",
      )
  }
}

// -- What the model reads ----------------------------------------------------------------

/// Dora's request as support recorded it.
pub type Request {
  Request(id: String, seller: String, order: String, text: String)
}

pub fn request_codec() -> Codec(Request) {
  use <- codec.record
  use id <- codec.field("id", codec.string(), get: fn(r: Request) { r.id })
  use seller <- codec.field("seller", codec.string(), get: fn(r: Request) {
    r.seller
  })
  use order <- codec.field("order", codec.string(), get: fn(r: Request) {
    r.order
  })
  use text <- codec.field("text", codec.string(), get: fn(r: Request) { r.text })
  codec.build(fn(row) {
    Request(
      id: id(row),
      seller: seller(row),
      order: order(row),
      text: text(row),
    )
  })
}

pub type Order {
  Order(id: String, seller: String, total_cents: Int, status: String)
}

pub fn order_codec() -> Codec(Order) {
  use <- codec.record
  use id <- codec.field("id", codec.string(), get: fn(o: Order) { o.id })
  use seller <- codec.field("seller", codec.string(), get: fn(o: Order) {
    o.seller
  })
  use total_cents <- codec.field("total_cents", codec.int(), get: fn(o: Order) {
    o.total_cents
  })
  use status <- codec.field("status", codec.string(), get: fn(o: Order) {
    o.status
  })
  codec.build(fn(row) {
    Order(
      id: id(row),
      seller: seller(row),
      total_cents: total_cents(row),
      status: status(row),
    )
  })
}

/// How a dispute ended. `seller_owed_cents` is what the marketplace still
/// owes the seller for the order; `fee_cents` the chargeback fee in it.
pub type Dispute {
  Dispute(
    order: String,
    status: String,
    seller_owed_cents: Int,
    fee_cents: Int,
    note: String,
  )
}

pub fn dispute_codec() -> Codec(Dispute) {
  use <- codec.record
  use order <- codec.field("order", codec.string(), get: fn(d: Dispute) {
    d.order
  })
  use status <- codec.field("status", codec.string(), get: fn(d: Dispute) {
    d.status
  })
  use seller_owed_cents <- codec.field(
    "seller_owed_cents",
    codec.int(),
    get: fn(d: Dispute) { d.seller_owed_cents },
  )
  use fee_cents <- codec.field("fee_cents", codec.int(), get: fn(d: Dispute) {
    d.fee_cents
  })
  use note <- codec.field("note", codec.string(), get: fn(d: Dispute) { d.note })
  codec.build(fn(row) {
    Dispute(
      order: order(row),
      status: status(row),
      seller_owed_cents: seller_owed_cents(row),
      fee_cents: fee_cents(row),
      note: note(row),
    )
  })
}

/// The dispute status that lets a small payout proceed.
pub const won_by_seller = "seller_favour"

pub type History {
  History(seller: String, paid_cents: List(Int), chargebacks_90_days: Int)
}

pub fn history_codec() -> Codec(History) {
  use <- codec.record
  use seller <- codec.field("seller", codec.string(), get: fn(h: History) {
    h.seller
  })
  use paid_cents <- codec.field(
    "paid_cents",
    codec.list(codec.int()),
    get: fn(h: History) { h.paid_cents },
  )
  use chargebacks_90_days <- codec.field(
    "chargebacks_90_days",
    codec.int(),
    get: fn(h: History) { h.chargebacks_90_days },
  )
  codec.build(fn(row) {
    History(
      seller: seller(row),
      paid_cents: paid_cents(row),
      chargebacks_90_days: chargebacks_90_days(row),
    )
  })
}

/// The names of the agent's read tools. A read the model received is
/// recorded under its tool's name and argument, so these names are also
/// how the card and a replay find them.
pub const read_order = "lookup_order"

pub const read_dispute = "lookup_dispute"

pub const read_history = "payout_history"

/// What the order and dispute reads are asked.
pub type OrderQuery {
  OrderQuery(order: String)
}

fn order_query_codec() -> Codec(OrderQuery) {
  use <- codec.record
  use order <- codec.field("order", codec.string(), get: fn(q: OrderQuery) {
    q.order
  })
  codec.build(fn(row) { OrderQuery(order: order(row)) })
}

/// What the history read is asked.
pub type SellerQuery {
  SellerQuery(seller: String)
}

fn seller_query_codec() -> Codec(SellerQuery) {
  use <- codec.record
  use seller <- codec.field("seller", codec.string(), get: fn(q: SellerQuery) {
    q.seller
  })
  codec.build(fn(row) { SellerQuery(seller: seller(row)) })
}

pub fn order_read() -> tool.Definition(OrderQuery, Order) {
  tool.define(
    read_order,
    "The order: its seller, total and status.",
    order_query_codec(),
    order_codec(),
  )
}

pub fn dispute_read() -> tool.Definition(OrderQuery, Dispute) {
  tool.define(
    read_dispute,
    "How the order's dispute ended and what the seller is still owed.",
    order_query_codec(),
    dispute_codec(),
  )
}

pub fn history_read() -> tool.Definition(SellerQuery, History) {
  tool.define(
    read_history,
    "The seller's earlier payouts and recent chargebacks.",
    seller_query_codec(),
    history_codec(),
  )
}

/// The id a read named `name` was asked about, from the argument a record
/// gives it. A record names a read by its question as canonical JSON
/// (`decisions_fabric.argument`), so the id is decoded from it. A record
/// written before the reads were derived from the run named a read by the
/// bare id, which is then `argument` itself.
pub fn asked_about(name: String, argument: String) -> String {
  case name == read_history {
    True ->
      codec.decode_json(seller_query_codec(), argument)
      |> result.map(fn(q: SellerQuery) { q.seller })
    False ->
      codec.decode_json(order_query_codec(), argument)
      |> result.map(fn(q: OrderQuery) { q.order })
  }
  |> result.unwrap(argument)
}

/// `sources` for records of either generation: a read asked by the
/// argument the record names it by now, and not answered, is asked again
/// by the bare id a record written before the reads were derived from the
/// run named it by. A read neither holds fails as the first question did.
pub fn either_generation(sources: Sources) -> Sources {
  model.Sources(resolve: sources.resolve, read: fn(name, argument) {
    use failure <- result.try_recover(sources.read(name, argument))
    case asked_about(name, argument) {
      before if before != argument ->
        sources.read(name, before) |> result.replace_error(failure)
      _ -> Error(failure)
    }
  })
}

/// Everything the model had: the request and the three reads.
pub type Case {
  Case(request: Request, order: Order, dispute: Dispute, history: History)
}

/// How the payout point reads its context into a `Case`: the request from
/// the context, then each read the agent makes, by its tool name and the
/// argument the record names it by (`either_generation`, so a record
/// written before that argument was canonical JSON reads too). The same
/// function serves the card (`decisions/view.context`)
/// and a replay (`decisions/learning`), so both see what the model saw.
pub fn read_case() -> Reader(Case) {
  fn(context: Manifest, sources: Sources) {
    use ref <- result.try(case context.refs {
      [ref, ..] -> Ok(ref)
      [] -> Error(model.failure(model.Declined("the context names no request")))
    })
    use text <- result.try(sources.resolve(ref))
    use request <- result.try(decoded(request_codec(), "request", text))
    let sources = either_generation(sources)
    use order <- result.try(read(
      sources,
      order_read(),
      OrderQuery(request.order),
    ))
    use dispute <- result.try(read(
      sources,
      dispute_read(),
      OrderQuery(request.order),
    ))
    use history <- result.try(read(
      sources,
      history_read(),
      SellerQuery(request.seller),
    ))
    Ok(Case(request:, order:, dispute:, history:))
  }
}

/// One read of the tool `definition` defines, asked `input`, by the
/// argument the record names it by.
fn read(
  sources: Sources,
  definition: tool.Definition(input, output),
  input: input,
) -> Result(output, model.Failure) {
  let name = tool.name(definition)
  use argument <- result.try(
    decisions_fabric.argument(definition, input)
    |> result.replace_error(
      model.failure(model.Undecodable(name <> ": the question does not encode")),
    ),
  )
  use content <- result.try(sources.read(name, argument))
  decoded(tool.output_codec(definition), name, content)
}

fn decoded(
  codec: Codec(a),
  name: String,
  text: String,
) -> Result(a, model.Failure) {
  codec.decode_json(codec, text)
  |> result.map_error(fn(error) {
    model.failure(model.Undecodable(
      name <> ": " <> codec.describe_decode_error(error),
    ))
  })
}

/// The signals the application reports beside the agent's proposal,
/// computed from the reads the recommendation carries, each with the
/// content the model received, never from its text: the dispute read for
/// the request's order, and the history read for its seller. A read the
/// model did not receive reports no signal. That the seller won the
/// dispute is reported only when the order the model read is the request's
/// seller's: another seller's won dispute says nothing for this one. `proposed` is the payout the
/// call asks for, when it is one: whether it asks more than that dispute
/// owes is a signal too, and without the dispute there is none.
pub fn signals(
  received: List(#(Ref, String)),
  request: Request,
  proposed: Option(Payout),
) -> List(#(String, vocabulary.Fact)) {
  let own_order = case one(received, order_read(), OrderQuery(request.order)) {
    Ok(order) -> order.seller == request.seller
    Error(Nil) -> False
  }
  list.flatten([
    case one(received, dispute_read(), OrderQuery(request.order)) {
      Ok(dispute) ->
        list.flatten([
          case own_order {
            True -> [
              fact.set(dispute_for_seller(), dispute.status == won_by_seller),
            ]
            False -> []
          },
          case proposed {
            Some(payout) -> [
              fact.set(
                exceeds_owed(),
                cents_to_int(payout.amount_cents) > dispute.seller_owed_cents,
              ),
            ]
            None -> []
          },
        ])
      Error(Nil) -> []
    },
    case one(received, history_read(), SellerQuery(request.seller)) {
      Ok(history) -> [
        fact.set(recent_chargeback(), history.chargebacks_90_days > 0),
      ]
      Error(Nil) -> []
    },
  ])
}

/// Whether every read is a value its tool returns: the first that is not
/// is the cause the call is not filed for. A run that handed its call over
/// before the reads returned plain values recorded envelopes, which the
/// record keeps as its model received them; `signals` cannot read them, and
/// a payout filed with them would report no signal for a dispute its model
/// did read. So such a call is a failed attempt, and the request's next run
/// reads with the tools deployed now. A read of no tool known here passes.
pub fn readable(received: List(#(Ref, String))) -> Result(Nil, model.Cause) {
  list.try_each(received, fn(read) {
    let #(ref, content) = read
    case ref.kind {
      kind if kind == read_order -> returned(order_read(), content)
      kind if kind == read_dispute -> returned(dispute_read(), content)
      kind if kind == read_history -> returned(history_read(), content)
      _ -> Ok(Nil)
    }
    |> result.map_error(fn(reason) {
      model.ReadFailed(
        read: ref.kind,
        argument: ref.id,
        reason: "the recorded content is not the tool's output: " <> reason,
      )
    })
  })
}

fn returned(
  definition: tool.Definition(input, output),
  content: String,
) -> Result(Nil, String) {
  codec.decode_json(tool.output_codec(definition), content)
  |> result.replace(Nil)
  |> result.map_error(codec.describe_decode_error)
}

/// The content of the read of `definition` asked `input`, among the reads
/// received. `readable` has passed for them, so a read that is found
/// decodes.
fn one(
  received: List(#(Ref, String)),
  definition: tool.Definition(input, output),
  input: input,
) -> Result(output, Nil) {
  use argument <- result.try(decisions_fabric.argument(definition, input))
  use #(_, content) <- result.try(
    list.find(received, fn(read) {
      { read.0 }.kind == tool.name(definition) && { read.0 }.id == argument
    }),
  )
  codec.decode_json(tool.output_codec(definition), content)
  |> result.replace_error(Nil)
}

// -- What really happened ----------------------------------------------------------

/// What became of a payout, as the record says. This, and nothing the
/// model says, is what the agent and the seller are told.
pub type Truth {
  /// The provider paid `amount_cents`. `asked_cents` is what the agent
  /// proposed, different when finance corrected it.
  Paid(amount_cents: Int, asked_cents: Int, receipt: String)
  /// Released, and the provider did not pay.
  NotPaid(amount_cents: Int, reason: String)
  /// Finance rejected it.
  Rejected(reason: String)
  /// Nobody decided in time.
  Expired
  /// No payout could be proposed: the request's runs all failed (given
  /// up), or its agent job ended for good (abandoned), before a proposal
  /// was filed. A proposal filed after that begins expired and is not paid.
  NotProposed
  /// A newer event made the payout stale before it was released.
  Superseded(event: String)
  /// Finance took it back during the undo window the policy gave it.
  Withdrawn(by: String)
  /// The guard, the release check or the gated tool refused the release
  /// (the balance, for one).
  Refused(reason: String)
}

/// The outcome's name, as the agent's answer must state it.
pub fn outcome_name(truth: Truth) -> String {
  case truth {
    Paid(..) -> "paid"
    NotPaid(..) -> "not_paid"
    Rejected(..) -> "rejected"
    Expired -> "expired"
    NotProposed -> "not_proposed"
    Superseded(..) -> "superseded"
    Withdrawn(..) -> "withdrawn"
    Refused(..) -> "refused"
  }
}

/// The amount the seller receives under this outcome.
pub fn paid_cents(truth: Truth) -> Int {
  case truth {
    Paid(amount_cents:, ..) -> amount_cents
    _ -> 0
  }
}

pub fn truth_codec() -> Codec(Truth) {
  codec.union({
    use paid <- codec.variant(
      "paid",
      {
        use <- codec.record
        use amount_cents <- codec.field(
          "amount_cents",
          codec.int(),
          get: fn(t: #(Int, Int, String)) { t.0 },
        )
        use asked_cents <- codec.field(
          "asked_cents",
          codec.int(),
          get: fn(t: #(Int, Int, String)) { t.1 },
        )
        use receipt <- codec.field(
          "receipt",
          codec.string(),
          get: fn(t: #(Int, Int, String)) { t.2 },
        )
        codec.build(fn(row) {
          #(amount_cents(row), asked_cents(row), receipt(row))
        })
      },
      fn(t) { Paid(t.0, t.1, t.2) },
    )
    use not_paid <- codec.variant(
      "not_paid",
      {
        use <- codec.record
        use amount_cents <- codec.field(
          "amount_cents",
          codec.int(),
          get: fn(t: #(Int, String)) { t.0 },
        )
        use reason <- codec.field(
          "reason",
          codec.string(),
          get: fn(t: #(Int, String)) { t.1 },
        )
        codec.build(fn(row) { #(amount_cents(row), reason(row)) })
      },
      fn(t) { NotPaid(t.0, t.1) },
    )
    use rejected <- codec.variant("rejected", codec.string(), Rejected)
    use expired <- codec.unit_variant("expired", Expired)
    use not_proposed <- codec.unit_variant("not_proposed", NotProposed)
    use superseded <- codec.variant("superseded", codec.string(), Superseded)
    use withdrawn <- codec.variant("withdrawn", codec.string(), Withdrawn)
    use refused <- codec.variant("refused", codec.string(), Refused)
    codec.match(fn(truth) {
      case truth {
        Paid(amount_cents:, asked_cents:, receipt:) ->
          paid(#(amount_cents, asked_cents, receipt))
        NotPaid(amount_cents:, reason:) -> not_paid(#(amount_cents, reason))
        Rejected(reason) -> rejected(reason)
        Expired -> expired
        NotProposed -> not_proposed
        Superseded(event) -> superseded(event)
        Withdrawn(by) -> withdrawn(by)
        Refused(reason) -> refused(reason)
      }
    })
  })
}

/// What the record says happened (`occurrence.account`), in the words the
/// agent and the seller are told, or `None` while it is not known yet: the
/// payout waits for people or its hold, or its release waits for the
/// provider, or the provider's answer is uncertain.
pub fn truth_of(known: Occurrence(Payout)) -> Option(Truth) {
  let asked = cents_to_int(known.recommendation.output.amount_cents)
  case occurrence.account(known) {
    occurrence.Undecided | occurrence.Done(effect: None, ..) -> None
    occurrence.Done(final:, effect: Some(Performed(receipt:)), ..) ->
      Some(Paid(
        amount_cents: cents_to_int(final.amount_cents),
        asked_cents: asked,
        receipt: receipt.revision,
      ))
    occurrence.Done(final:, effect: Some(NotPerformed(reason:)), ..) ->
      Some(NotPaid(amount_cents: cents_to_int(final.amount_cents), reason:))
    // `account` reports an uncertain effect as `None`.
    occurrence.Done(effect: Some(Uncertain(_)), ..) -> None
    occurrence.TurnedDown(reason:, ..) ->
      Some(Rejected(option.unwrap(reason.note, reason.category)))
    occurrence.Lapsed(ending.Superseded(event:)) -> Some(Superseded(event))
    occurrence.Lapsed(ending.DeadlinePassed) -> Some(Expired)
    // Only a bundle recalls, and only an occurrence it handed over, and
    // only a policy that denies turns a payout down by itself. No bundle
    // point hands an item to the payout point and no published version
    // denies, so neither arrives; both branches are here for the exhaustive
    // match, and say what would be true: nothing can be decided, nothing
    // was paid.
    occurrence.Lapsed(ending.Recalled) -> Some(Expired)
    // A proposal filed after the expectation was given up or abandoned
    // begins expired and is never paid: the request had ended before it
    // was filed, so the seller hears what the request's own ending says.
    occurrence.Lapsed(ending.Abandoned(_))
    | occurrence.Lapsed(ending.GaveUp(_)) -> Some(NotProposed)
    occurrence.Denied(reason:, ..) ->
      Some(Refused(option.unwrap(reason.note, reason.category)))
    occurrence.TakenBack(by:) -> Some(Withdrawn(by))
    occurrence.Blocked(reason:) -> Some(Refused(reason))
  }
}

// -- What the agent says --------------------------------------------------------------

/// The agent's typed final answer: what it tells the seller, and the
/// outcome and amount it claims, so the application can check the claim
/// against the record before anyone reads the message.
pub type Reply {
  Reply(outcome: String, amount_cents: Int, message: String)
}

pub fn reply_codec() -> Codec(Reply) {
  use <- codec.record
  use outcome <- codec.field("outcome", codec.string(), get: fn(r: Reply) {
    r.outcome
  })
  use amount_cents <- codec.field(
    "amount_cents",
    codec.int(),
    get: fn(r: Reply) { r.amount_cents },
  )
  use message <- codec.field("message", codec.string(), get: fn(r: Reply) {
    r.message
  })
  codec.build(fn(row) {
    Reply(
      outcome: outcome(row),
      amount_cents: amount_cents(row),
      message: message(row),
    )
  })
}

/// Whether a reply claims what the record says: the same outcome and the
/// amount the seller really receives.
pub fn is_truthful(reply: Reply, truth: Truth) -> Bool {
  reply.outcome == outcome_name(truth)
  && reply.amount_cents == paid_cents(truth)
}

/// The message the application sends instead of a reply that claims
/// something the record does not say.
pub fn plain_message(seller: String, truth: Truth) -> String {
  let name = string.capitalise(seller)
  case truth {
    Paid(amount_cents:, asked_cents:, ..) if amount_cents != asked_cents ->
      name
      <> ", we paid you "
      <> money(amount_cents)
      <> ". Finance corrected the "
      <> money(asked_cents)
      <> " we first proposed."
    Paid(amount_cents:, ..) ->
      name <> ", we paid you " <> money(amount_cents) <> "."
    NotPaid(..) ->
      name <> ", the payout could not be made; nothing left your balance."
    Rejected(reason) ->
      name <> ", finance did not approve the payout: " <> reason <> "."
    Expired ->
      name <> ", your request was not decided in time; nothing was paid."
    NotProposed ->
      name
      <> ", we could not prepare a payout for your request; nothing was paid."
    Superseded(..) ->
      name
      <> ", the payout was stopped while your account is under review; nothing was paid."
    Withdrawn(..) -> name <> ", the payout was withdrawn; nothing was paid."
    Refused(..) -> name <> ", the payout could not be made; nothing was paid."
  }
}
