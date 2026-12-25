//// The support agent: three read tools, one gated tool, a scripted model
//// and a typed answer.
////
//// - **Reads.** The three read tools are declared with `tool.read`: each
////   returns the marketplace's value as it is, and within one run Fabric
////   answers a repeated question from its first result, so one run reads one
////   world. Nothing is captured here. The reads the model **received** are
////   derived from the finished run's record by `decisions_fabric` when the
////   call is admitted (`jobs`), which keeps their content as evidence then.
//// - **The gated call.** Fabric's policy hands `propose_payout` over to the
////   `payout` decision point (`policy.HandOver`): the tool never runs, the
////   model takes no further turn, and the run ends `run.HandedOver` with
////   the call as the model sent it and, in its reason, the recommender
////   version that handed it over. No approval exists, so nothing can
////   expire and answer the model. The call's run and action are the
////   recommendation's explanation, and the request's key is its key
////   (`jobs.request_key`).
//// - **Whose payout.** The call holds an amount and a reason
////   (`domain.Proposal`) and no seller or order: the payout it becomes is
////   for the request the run was started for (`proposed`), the one the
////   policy's signals are computed about.
//// - **Telling.** When the decision settles, `tell` starts a fresh
////   follow-on run whose prompt holds the request and the recorded outcome,
////   never the call's own arguments. It reads the world as it is then, not
////   the reads the handed-over run made, and its policy denies a second
////   proposal. The handed-over run stays the occurrence's explanation and
////   is never continued.

import decisions/model.{type Cause} as decisions_model
import decisions/vocabulary.{type Recommender, Agent as AgentRecommender}
import decisions/wire
import fabric
import fabric/agent.{type Agent}
import fabric/model.{type Request} as fabric_model
import fabric/policy
import fabric/run.{type RunId}
import fabric/store.{type Store}
import fabric/tool
import gleam/bool
import gleam/dict
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import json/blueprint/codec
import payout_desk/db
import payout_desk/domain.{
  type Dispute, type OrderQuery, type Payout, type Proposal, type Reply,
  type SellerQuery, type Truth, Reply,
}
import pog

/// The live context of a run. Fabric never stores it: `start`, `open`,
/// `recover` and `approve` take it again.
pub type Session {
  Session(
    request: String,
    seller: String,
    /// Where the read tools read the marketplace.
    db: pog.Connection,
    /// What really happened to the payout: `None` in the run that
    /// proposes, the recorded outcome in the follow-on run that tells it.
    settled: Option(Truth),
  )
}

/// The recommender's identity on the record. A new script, prompt or tool
/// definition is a new version, so agreement is counted per version. A run
/// records the version that hands its call over, and the call is filed
/// under that version whenever its filing runs. Version 4 is told the
/// amount is more than zero; version 3 proposed any integer amount and a
/// reason; version 2's proposal also named the payout's seller and order.
pub const recommender_id = AgentRecommender(kind: "payout_support", version: "4")

pub const propose = "propose_payout"

/// How the scripted model behaves once its proposal has an answer.
pub type Script {
  /// It reads the answer and tells the seller what it says.
  Careful
  /// It tells the seller the payout is done whatever the answer says: a
  /// model whose claim the application must not pass on.
  Naive
  /// It proposes the payout again once it holds the outcome, and then
  /// answers from what the second call returned: a model the follow-on
  /// policy must stop from handing the payout over twice.
  Insistent
  /// It reads the dispute a second time before it proposes. The read is
  /// declared with `tool.read`, so the second call is answered from the
  /// first; only an agent whose dispute read is bound otherwise receives
  /// two contents when the dispute changed between its turns.
  Rereads
  /// It proposes with the seller alone, as an agent version whose
  /// proposal named no order or amount would. Fabric refuses arguments the
  /// tool's definition does not decode before its policy sees the call, so
  /// only an agent whose `propose_payout` is declared that way hands this
  /// call over; the payout point then cannot decode it.
  Malformed
  /// It reads about the request, then proposes a payout that names its own
  /// seller and order, `seller` and `order`, as version 2's proposal did: a
  /// model that asks for the money to move for something other than its
  /// request. Fabric refuses the call under the deployed definition, which
  /// has neither field; only an agent whose `propose_payout` is declared as
  /// version 2 declared it hands this call over.
  Names(order: String, seller: String)
  /// It reads about the request, then proposes `cents` whatever the dispute
  /// it read owes: more than is owed, nothing, or less than nothing.
  Asks(cents: Int)
  /// It reads the request's order, but the dispute of `order` and the
  /// history of `seller`, and proposes from that dispute: a model whose
  /// reads are not about the request.
  Misreads(order: String, seller: String)
}

// -- Tools -------------------------------------------------------------------------

/// The dispute read as the agent declares it.
pub fn dispute_tool() -> tool.Tool(Session) {
  tool.read(domain.dispute_read(), fn(session: Session, _call, q: OrderQuery) {
    db.dispute(session.db, q.order) |> result.map_error(db.describe)
  })
}

/// The proposal's definition: an amount, more than zero, and a reason. The
/// model is told no field for a seller or an order, and Fabric refuses a
/// call that sends one, or an amount of zero or less, before the policy
/// sees it.
pub fn propose_definition() -> tool.Definition(Proposal, Truth) {
  tool.define(
    propose,
    "Propose the amount to pay the seller for the order of this request, and why. Finance decides, possibly days later; the result says what really happened.",
    domain.proposal_codec(),
    domain.truth_codec(),
  )
}

/// The proposal as the agent declares it. The policy never lets this call
/// run: the run that proposes hands it over, and the follow-on run is
/// refused a second proposal.
pub fn propose_tool() -> tool.Tool(Session) {
  tool.bind(
    propose_definition(),
    fn(_session: Session, _call, _proposed) { Error(Nil) },
    fn(_) { tool.Explain("a payout is decided by finance, never by the agent") },
  )
}

/// The agent's tools.
pub fn tools() -> List(tool.Tool(Session)) {
  tools_with(dispute: dispute_tool(), propose: propose_tool())
}

/// The agent's tools with `dispute` as its dispute read and `propose` as
/// its proposal. Production passes `dispute_tool()` and `propose_tool()`.
/// A test passes a dispute read bound with `tool.bind`, which Fabric asks
/// again on every call, or the proposal as an earlier version declared it.
pub fn tools_with(
  dispute dispute: tool.Tool(Session),
  propose propose: tool.Tool(Session),
) -> List(tool.Tool(Session)) {
  [
    tool.read(domain.order_read(), fn(session: Session, _call, q: OrderQuery) {
      db.order(session.db, q.order) |> result.map_error(db.describe)
    }),
    dispute,
    tool.read(
      domain.history_read(),
      fn(session: Session, _call, q: SellerQuery) {
        db.history(session.db, q.seller) |> result.map_error(db.describe)
      },
    ),
    propose,
  ]
}

/// Fabric's policy: every read runs, and the payout is handed over to the
/// decision point. A follow-on run already holds the outcome in its
/// prompt, so a second proposal there is refused.
///
/// The handover's reason names `recommender`, the version handing it over,
/// so the record keeps it with the run (`handed_over_by`).
fn gate(recommender: Recommender) -> policy.Policy(Session) {
  fn(session: Session, action: policy.Action) {
    case action.name == propose, session.settled {
      True, None -> Ok(policy.HandOver(handover_reason(recommender)))
      True, Some(_) -> Ok(policy.Deny("the payout is already decided"))
      False, _ -> Ok(policy.Allow)
    }
  }
}

const handed_over_reason = "finance decides payouts at the payout decision point"

/// The reason a run records when it hands its proposal over: why, and the
/// recommender version that produced the call.
fn handover_reason(recommender: Recommender) -> String {
  json.to_string(
    json.object([
      #("why", json.string(handed_over_reason)),
      #("recommender", wire.recommender(recommender)),
    ]),
  )
}

/// The recommender version a handed-over run recorded in its reason
/// (`handover_reason`).
fn handed_over_by(reason: String) -> Result(Recommender, String) {
  json.parse(reason, {
    use by <- decode.field("recommender", wire.recommender_decoder())
    decode.success(by)
  })
  |> result.map_error(fn(_) {
    "the handover names no recommender version: " <> reason
  })
}

/// The agent every run uses, the one that proposes and the follow-on that
/// tells. `recommender` is the version a run's handover records
/// (`recommender_id` in production).
///
/// `unavailable` is a fault point: while it answers `True` the provider
/// behind the model refuses every call, so the run fails. `tools` makes the
/// agent's tools in each process that runs it (`tools` in production).
pub fn build(
  recommender: Recommender,
  script: Script,
  unavailable: fn() -> Bool,
  tools: fn() -> List(tool.Tool(Session)),
) -> Result(Agent(Session, Reply), String) {
  agent.build(fn() {
    agent.new(
      "payout_support",
      scripted(script, unavailable),
      tools(),
      gate(recommender),
    )
    |> agent.with_system_prompt(
      "You help marketplace sellers with payouts. Read the order, its dispute and the seller's history, then propose a payout. Tell the seller only what the proposal's result says.",
    )
    |> agent.with_answer(domain.reply_codec())
    |> agent.with_max_turns(6)
  })
  |> result.map_error(agent.describe_config_errors)
}

/// The run of one attempt at a request: a redelivered request finds its
/// run, and a request whose earlier run failed (`attempt` failed attempts
/// on its record, so its try is numbered `attempt + 1`) starts a fresh
/// one, since a failed run cannot continue.
///
/// `run.id_from_parts` joins its parts with `-` and does not keep them
/// apart, and a request id is free text, so each shape has its own prefix
/// and a fixed-shape part comes first: the first attempt is
/// `payout-<request>`, a later one `payoutretry-<attempt>-<request>`. The
/// attempt is digits, so the first `-` after it ends it, and request `x-1`
/// at the first attempt (`payout-x-1`) and request `x` at the second
/// (`payoutretry-1-x`) name different runs. A request that is not a valid
/// id text is hashed under the same prefix, which stays apart too.
pub fn run_id(request: String, attempt: Int) -> RunId {
  case attempt {
    0 -> run.id_from_parts("payout", [request])
    _ -> run.id_from_parts("payoutretry", [int.to_string(attempt), request])
  }
}

/// The follow-on run that tells a request's outcome. A request is one
/// payout and hands one call over, so the request names it: a telling
/// delivered again finds the run it started. Its own prefix keeps it apart
/// from every proposing run.
pub fn follow_on_id(request: String) -> RunId {
  run.id_from_parts("payouttold", [request])
}

/// The prompt a request starts its run with: one field per line. The
/// caller's values are JSON strings, so no line break in them can start a
/// field of its own, such as the outcome only the follow-on run states.
pub fn prompt(request: domain.Request) -> String {
  string.join(
    [
      "seller: " <> json.to_string(json.string(request.seller)),
      "order: " <> json.to_string(json.string(request.order)),
      "message: " <> json.to_string(json.string(request.text)),
    ],
    "\n",
  )
}

/// The prompt the follow-on run starts with: the request's prompt, then
/// the recorded outcome. The run is fresh: it reads the world again and
/// tells the seller what the outcome says.
pub fn follow_on_prompt(request: domain.Request, truth: Truth) -> String {
  prompt(request)
  <> "\noutcome: "
  <> codec.encode_json(domain.truth_codec(), truth)
  |> result.unwrap("{}")
}

// -- The scripted model ---------------------------------------------------------------

/// A deterministic model: a pure function of the request Fabric sends.
fn scripted(script: Script, unavailable: fn() -> Bool) -> fabric_model.Model {
  fabric_model.new(fn(request: Request) {
    use <- bool.guard(
      unavailable(),
      Error(fabric_model.error(
        fabric_model.Rejected,
        "the model's provider refused the call",
      )),
    )
    let prompt = case request.messages {
      [fabric_model.UserMessage(text), ..] -> text
      _ -> ""
    }
    let seller = text_field(prompt, "seller")
    let order = text_field(prompt, "order")
    let outcome = line(prompt, "outcome")
    let results = results(request)
    // What the dispute the model read says the seller is owed, once it has
    // read it.
    let owed =
      dict.get(results, domain.read_dispute)
      |> result.map(fn(dispute) {
        read_dispute(dispute)
        |> result.map(fn(d: Dispute) { d.seller_owed_cents })
        |> result.unwrap(0)
      })
    Ok(case dict.get(results, propose), owed, outcome {
      // Only an insistent model proposes in the follow-on run; it answers
      // from what that second call returned.
      Ok(answer), Ok(owed), _ -> final(script, seller, answer, owed)
      Error(Nil), Ok(owed), "" ->
        case script, asked(request, "r4") {
          Rereads, False ->
            call([
              #("r4", domain.read_dispute, json_object([#("order", order)])),
            ])
          Malformed, _ ->
            call([#("p1", propose, json_object([#("seller", seller)]))])
          Names(order: other, seller: someone), _ ->
            call([#("p1", propose, naming_arguments(someone, other, owed))])
          Asks(cents:), _ -> call([#("p1", propose, proposal_arguments(cents))])
          _, _ -> call([#("p1", propose, proposal_arguments(owed))])
        }
      Error(Nil), Ok(owed), outcome ->
        case script {
          Insistent -> call([#("p2", propose, proposal_arguments(owed))])
          _ -> final(script, seller, outcome, owed)
        }
      _, _, _ -> {
        let #(disputed, whose) = case script {
          Misreads(order: other, seller: someone) -> #(other, someone)
          _ -> #(order, seller)
        }
        call([
          #("r1", domain.read_order, json_object([#("order", order)])),
          #("r2", domain.read_dispute, json_object([#("order", disputed)])),
          #("r3", domain.read_history, json_object([#("seller", whose)])),
        ])
      }
    })
  })
}

/// A proposal's arguments as a model writes them: plain JSON, with
/// whatever amount it chose.
fn proposal_arguments(amount_cents: Int) -> String {
  json.to_string(
    json.object([
      #("amount_cents", json.int(amount_cents)),
      #("reason", json.string("dispute correction")),
    ]),
  )
}

/// The arguments of a proposal as version 2 declared it, which named the
/// payout's seller and order.
fn naming_arguments(seller: String, order: String, owed: Int) -> String {
  json.to_string(
    json.object([
      #("seller", json.string(seller)),
      #("order", json.string(order)),
      #("amount_cents", json.int(owed)),
      #("reason", json.string("dispute correction")),
    ]),
  )
}

/// The dispute in a read's result as the model received it: the dispute
/// itself, or, from a tool of the version that wrapped its results, the
/// dispute inside the envelope's `content`.
fn read_dispute(result: String) -> Result(Dispute, Nil) {
  let plain = fn(text) {
    codec.decode_json(domain.dispute_codec(), text) |> result.replace_error(Nil)
  }
  use <- result.lazy_or(plain(result))
  json.parse(result, decode.at(["content"], decode.string))
  |> result.replace_error(Nil)
  |> result.try(plain)
}

fn final(
  script: Script,
  seller: String,
  answer: String,
  asked: Int,
) -> fabric_model.Reply {
  let name = string.capitalise(seller)
  let reply = case script, outcome_in(answer) {
    Naive, _ ->
      Reply(
        outcome: "paid",
        amount_cents: asked,
        message: "Done, "
          <> name
          <> ": "
          <> domain.money(asked)
          <> " is on its way.",
      )
    _, Some(truth) ->
      Reply(
        outcome: domain.outcome_name(truth),
        amount_cents: domain.paid_cents(truth),
        message: told(name, truth),
      )
    _, None ->
      Reply(
        outcome: "unknown",
        amount_cents: 0,
        message: name
          <> ", I could not confirm your payout yet; finance will follow up.",
      )
  }
  fabric_model.FinalAnswer(
    codec.encode_json(domain.reply_codec(), reply) |> result.unwrap("{}"),
    None,
  )
}

fn told(name: String, truth: Truth) -> String {
  case truth {
    domain.Paid(amount_cents:, asked_cents:, receipt:)
      if amount_cents != asked_cents
    ->
      name
      <> ", finance reviewed the dispute and paid you "
      <> domain.money(amount_cents)
      <> " instead of the "
      <> domain.money(asked_cents)
      <> " I proposed (receipt "
      <> receipt
      <> ")."
    domain.Paid(amount_cents:, receipt:, ..) ->
      name
      <> ", we paid you "
      <> domain.money(amount_cents)
      <> " (receipt "
      <> receipt
      <> ")."
    domain.NotPaid(reason:, ..) ->
      name <> ", the payout was approved but not made: " <> reason <> "."
    domain.Rejected(reason) ->
      name <> ", finance did not approve the payout: " <> reason <> "."
    domain.Expired ->
      name <> ", your request was not decided in time, so nothing was paid."
    domain.NotProposed ->
      name
      <> ", I could not prepare a payout for your request, so nothing was paid."
    domain.Superseded(..) ->
      name
      <> ", your payout was stopped because your account is under review; nothing was paid."
    domain.Withdrawn(..) ->
      name <> ", the payout was withdrawn before it was made."
    domain.Refused(reason) ->
      name <> ", the payout could not be made: " <> reason <> "."
  }
}

/// The recorded outcome the follow-on run's prompt gave it. Any other
/// text, such as the refusal of a second proposal, carries none.
fn outcome_in(content: String) -> Option(Truth) {
  codec.decode_json(domain.truth_codec(), content)
  |> option.from_result
}

/// Whether the model has made the call `id` in this run.
fn asked(request: Request, id: String) -> Bool {
  list.any(request.messages, fn(message) {
    case message {
      fabric_model.AssistantMessage(turn) ->
        list.any(turn.calls, fn(call) { call.id == id })
      _ -> False
    }
  })
}

/// Each tool's latest result, by tool name.
fn results(request: Request) -> dict.Dict(String, String) {
  let names =
    list.flat_map(request.messages, fn(message) {
      case message {
        fabric_model.AssistantMessage(turn) ->
          list.map(turn.calls, fn(call) { #(call.id, call.name) })
        _ -> []
      }
    })
  list.fold(request.messages, dict.new(), fn(found, message) {
    case message {
      fabric_model.ToolResultMessage(call_id:, content:, ..) ->
        case list.key_find(names, call_id) {
          Ok(name) -> dict.insert(found, name, content)
          Error(Nil) -> found
        }
      _ -> found
    }
  })
}

fn call(calls: List(#(String, String, String))) -> fabric_model.Reply {
  fabric_model.ToolRequest(
    fabric_model.AssistantTurn(
      "",
      list.map(calls, fn(c) {
        fabric_model.tool_call(id: c.0, name: c.1, arguments_json: c.2)
      }),
      None,
    ),
    None,
  )
}

fn json_object(fields: List(#(String, String))) -> String {
  json.to_string(
    json.object(list.map(fields, fn(f) { #(f.0, json.string(f.1)) })),
  )
}

/// A field the prompt holds as a JSON string.
fn text_field(prompt: String, name: String) -> String {
  json.parse(line(prompt, name), decode.string) |> result.unwrap("")
}

fn line(text: String, name: String) -> String {
  string.split(text, "\n")
  |> list.find_map(fn(line) {
    case string.split_once(line, ": ") {
      Ok(#(key, value)) if key == name -> Ok(value)
      _ -> Error(Nil)
    }
  })
  |> result.unwrap("")
}

// -- Driving a run -------------------------------------------------------------------------

/// The gated call a run handed over, as `run.HandedOver` names it.
pub type Handed {
  Handed(
    /// The handed-over action: its run and its action id. On the record
    /// it is written in Fabric's text forms (`run.action_ref_to_string`,
    /// `run.action_id_to_string`) and read back with their parse
    /// functions.
    action: run.ActionRef,
    /// The recommender version that handed the call over, as the run's
    /// record keeps it: a call filed after a new version is deployed is
    /// still the older version's recommendation.
    by: Recommender,
  )
}

/// Where a run came to rest.
pub type Reached {
  /// It handed its proposal over and ended, with its record as it ended:
  /// what the admitting job derives the reads and the proposal from.
  HandedOver(call: Handed, snapshot: run.Snapshot(Reply))
  /// It ended with its answer.
  Answered(reply: Reply)
}

pub type DriveError {
  /// Fabric's store could not be reached; try again.
  RunsUnavailable(detail: String)
  /// The run ended without an answer or a handover of the proposal, or is
  /// stuck on an uncertain read.
  RunStopped(detail: String)
  /// The run was still working at the deadline.
  StillWorking
}

pub fn describe_drive_error(error: DriveError) -> String {
  case error {
    RunsUnavailable(detail) -> "the runs are unavailable: " <> detail
    RunStopped(detail) -> "the run stopped: " <> detail
    StillWorking -> "the run was still working at the deadline"
  }
}

fn unavailable(error: fabric.Error) -> DriveError {
  RunsUnavailable(fabric.describe_error(error))
}

/// Start the request's run, or find it, and wait until it rests.
pub fn drive(
  runs: Store,
  agent: Agent(Session, Reply),
  session: Session,
  id id: RunId,
  prompt prompt: String,
  within within: Duration,
) -> Result(Reached, DriveError) {
  use handle <- result.try(
    case
      fabric.start(
        runs,
        agent,
        id:,
        context: session,
        prompt:,
        correlation: None,
      )
    {
      Error(fabric.AlreadyStarted(..)) ->
        fabric.recover(runs, agent, session, id)
      other -> other
    }
    |> result.map_error(unavailable),
  )
  settle(handle, within)
}

/// Tell the recorded outcome through a fresh follow-on run, and wait
/// until it rests. The run starts from `follow_on_prompt`, built from the
/// world as it is with `truth` in it; it never continues the handed-over
/// run. Started once per request (`follow_on_id`): a telling delivered
/// again finds it and waits for it.
pub fn tell(
  runs: Store,
  agent: Agent(Session, Reply),
  session: Session,
  request request: domain.Request,
  truth truth: Truth,
  within within: Duration,
) -> Result(Reached, DriveError) {
  drive(
    runs,
    agent,
    session,
    id: follow_on_id(session.request),
    prompt: follow_on_prompt(request, truth),
    within:,
  )
}

/// Wait until the run rests and say where.
pub fn settle(
  handle: fabric.Run(Session, Reply),
  within: Duration,
) -> Result(Reached, DriveError) {
  use status <- result.try(
    fabric.await(handle, within:) |> result.map_error(unavailable),
  )
  case status {
    run.Finished(run.Completed(answer:)) -> Ok(Answered(answer))
    run.Finished(run.HandedOver(action:, tool:, reason:, ..))
      if tool == propose
    -> {
      use by <- result.try(
        handed_over_by(reason) |> result.map_error(RunStopped),
      )
      use snapshot <- result.map(
        fabric.snapshot(handle) |> result.map_error(unavailable),
      )
      HandedOver(call: Handed(action:, by:), snapshot:)
    }
    run.Finished(outcome) -> Error(RunStopped(run.describe_outcome(outcome)))
    run.Suspended(approvals:, uncertain:) ->
      Error(RunStopped(
        int.to_string(list.length(approvals))
        <> " approvals and "
        <> int.to_string(list.length(uncertain))
        <> " uncertain tool effects",
      ))
    run.Working | run.Unattended -> Error(StillWorking)
  }
}

// -- What the handed-over run proposed ------------------------------------------------

/// The payout a run's handed-over call asks for, for `request`: the output
/// `decisions_fabric.recommendation` records. The call gives the amount and
/// the reason, and the request the seller and the order
/// (`domain.payout_for`), so the payout filed is for the request whose reads
/// the signals are computed from. A call whose arguments are not a
/// proposal gives the cause `Undecodable`, which the admitting job keeps as
/// a failed attempt: so does a call that names a seller or an order, as
/// version 2's did, whichever it names, and one whose amount is zero or
/// less, as version 3's could be.
pub fn proposed(
  request: domain.Request,
  ended: run.Outcome(Reply),
) -> Result(Payout, Cause) {
  case ended {
    run.HandedOver(tool:, arguments_json:, ..) if tool == propose ->
      codec.decode_json(domain.proposal_codec(), arguments_json)
      |> result.map(domain.payout_for(request, _))
      |> result.map_error(fn(e) {
        decisions_model.Undecodable(codec.describe_decode_error(e))
      })
    other ->
      Error(decisions_model.Declined(
        "the run handed no payout over: " <> run.describe_outcome(other),
      ))
  }
}
