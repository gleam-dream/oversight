//// The support desk's business records and their one set of JSON codecs.
////
//// Each codec is declared once here and used for everything: the fabric
//// tool definitions (which derive the schema the model sees), the policy's
//// typed match on a refund, the scripted services' wire bodies, and the
//// agent's typed final `Resolution` (`agent.with_answer`).

import fabric/tool
import json/blueprint/codec.{type Codec}

pub type OrderQuery {
  OrderQuery(order_id: String)
}

pub type Order {
  Order(order_id: String, customer: String, total_cents: Int, status: String)
}

pub type Eligibility {
  Eligibility(
    order_id: String,
    eligible: Bool,
    refundable_cents: Int,
    note: String,
  )
}

pub type RefundRequest {
  RefundRequest(order_id: String, amount_cents: Int, reason: String)
}

pub type RefundReceipt {
  RefundReceipt(
    refund_id: String,
    order_id: String,
    amount_cents: Int,
    ledger_entry: Int,
  )
}

pub type Outcome {
  Refunded
  Declined
  NotEligible
  RefundFailed
  Unconfirmed
}

/// The agent's typed final answer.
pub type Resolution {
  Resolution(
    order_id: String,
    outcome: Outcome,
    refunded_cents: Int,
    message: String,
  )
}

/// The largest refund the desk ever issues, in cents.
pub const max_refund_cents = 1_000_000

// Codecs ------------------------------------------------------------------

pub fn order_query() -> Codec(OrderQuery) {
  use <- codec.record
  use order_id <- codec.field(
    "order_id",
    codec.string() |> codec.describe("Order id, A-123"),
    get: fn(q) { q.order_id },
  )
  codec.build(fn(row) { OrderQuery(order_id: order_id(row)) })
}

pub fn order() -> Codec(Order) {
  use <- codec.record
  use order_id <- codec.field("order_id", codec.string(), get: fn(o) {
    o.order_id
  })
  use customer <- codec.field("customer", codec.string(), get: fn(o) {
    o.customer
  })
  use total_cents <- codec.field("total_cents", codec.int(), get: fn(o) {
    o.total_cents
  })
  use status <- codec.field("status", codec.string(), get: fn(o) { o.status })
  codec.build(fn(row) {
    Order(
      order_id: order_id(row),
      customer: customer(row),
      total_cents: total_cents(row),
      status: status(row),
    )
  })
}

pub fn eligibility() -> Codec(Eligibility) {
  use <- codec.record
  use order_id <- codec.field("order_id", codec.string(), get: fn(e) {
    e.order_id
  })
  use eligible <- codec.field("eligible", codec.bool(), get: fn(e) {
    e.eligible
  })
  use refundable_cents <- codec.field(
    "refundable_cents",
    codec.int(),
    get: fn(e) { e.refundable_cents },
  )
  use note <- codec.field("note", codec.string(), get: fn(e) { e.note })
  codec.build(fn(row) {
    Eligibility(
      order_id: order_id(row),
      eligible: eligible(row),
      refundable_cents: refundable_cents(row),
      note: note(row),
    )
  })
}

pub fn refund_request() -> Codec(RefundRequest) {
  use <- codec.record
  use order_id <- codec.field("order_id", codec.string(), get: fn(r) {
    r.order_id
  })
  use amount_cents <- codec.field(
    "amount_cents",
    codec.integer_between(1, max_refund_cents)
      |> codec.describe("Refund amount in cents"),
    get: fn(r) { r.amount_cents },
  )
  use reason <- codec.field("reason", codec.string(), get: fn(r) { r.reason })
  codec.build(fn(row) {
    RefundRequest(
      order_id: order_id(row),
      amount_cents: amount_cents(row),
      reason: reason(row),
    )
  })
}

pub fn refund_receipt() -> Codec(RefundReceipt) {
  use <- codec.record
  use refund_id <- codec.field("refund_id", codec.string(), get: fn(r) {
    r.refund_id
  })
  use order_id <- codec.field("order_id", codec.string(), get: fn(r) {
    r.order_id
  })
  use amount_cents <- codec.field("amount_cents", codec.int(), get: fn(r) {
    r.amount_cents
  })
  use ledger_entry <- codec.field("ledger_entry", codec.int(), get: fn(r) {
    r.ledger_entry
  })
  codec.build(fn(row) {
    RefundReceipt(
      refund_id: refund_id(row),
      order_id: order_id(row),
      amount_cents: amount_cents(row),
      ledger_entry: ledger_entry(row),
    )
  })
}

pub fn outcome() -> Codec(Outcome) {
  codec.string_enum([
    #("refunded", Refunded),
    #("declined", Declined),
    #("not_eligible", NotEligible),
    #("failed", RefundFailed),
    #("unconfirmed", Unconfirmed),
  ])
}

pub fn resolution() -> Codec(Resolution) {
  use <- codec.record
  use order_id <- codec.field("order_id", codec.string(), get: fn(r) {
    r.order_id
  })
  use outcome <- codec.field("outcome", outcome(), get: fn(r) { r.outcome })
  use refunded_cents <- codec.field("refunded_cents", codec.int(), get: fn(r) {
    r.refunded_cents
  })
  use message <- codec.field("message", codec.string(), get: fn(r) { r.message })
  codec.build(fn(row) {
    Resolution(
      order_id: order_id(row),
      outcome: outcome(row),
      refunded_cents: refunded_cents(row),
      message: message(row),
    )
  })
}

// Tool definitions --------------------------------------------------------

pub fn lookup_order() -> tool.Definition(OrderQuery, Order) {
  tool.define(
    "lookup_order",
    "Look up an order: customer, total and status.",
    order_query(),
    order(),
  )
}

pub fn check_refund_eligibility() -> tool.Definition(OrderQuery, Eligibility) {
  tool.define(
    "check_refund_eligibility",
    "Say whether an order can be refunded, and for how much.",
    order_query(),
    eligibility(),
  )
}

pub fn issue_refund() -> tool.Definition(RefundRequest, RefundReceipt) {
  tool.define(
    "issue_refund",
    "Refund an order. Needs a human approver above the desk's limit.",
    refund_request(),
    refund_receipt(),
  )
}
