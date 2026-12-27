#import "../.render/designlib.typ": *

#let title = [Composition applications]
#let accent = "violet"

#let body = [
  #section(title: "Foundation", lead: "Each application is a separately compiled consumer that completes one task across several package authorities, using its own domain types, policies, startup and shutdown.", body: [
    #goal(title: "Complete real tasks through public contracts")[An application performs an ordinary task, an advanced configuration, native-value handling and a failure recovery using only public package modules.]
    #goal(title: "Expose recovery paths without credentials")[A #term("term-scripted-peer") and a disposable database reproduce lost replies, refusals, process loss and cancellation locally, so recovery behavior is executable without provider accounts.]
    #no-goal(title: "A production deployment template")[An application demonstrates a composition. It is not a complete ledger, account system, session transport, accounting specification or compliance assessment.]
    #invariant(title: "Application records own application facts", enforcement: "convention")[Payment, order, session and release facts live in application-owned records. Library records establish delivery, workflow or conversation state and never replace them.]
    #principle(title: "A recipe translates and never extends a contract", lens: "composition")[A #term("term-consumer-recipe") maps one package's public result into another's input. It adds no state machine, retry engine or bridge dependency of its own.]
    The application set and its package boundaries are recorded in #adr(3), #adr(10), #adr(13), #adr(16), #adr(17), #adr(18), #adr(33) and #adr(47).
  ])

  #pending-ledger(
    pending-entry(title: "Provider contract lacks proof of non-execution", kind: "ruling", since: "2026-10-07")[Releasing an unconfirmed payment reservation needs a provider contract that excludes late execution. The scripted provider supplies lookup evidence only for completed payments, so an unavailable lookup or an absence never releases a reservation. See #adr(11).],
    pending-entry(title: "Application invariants are unchecked against the apps", kind: "verify", since: "2026-10-17")[The invariants and behavior rules for the compiled applications were folded from retired application READMEs and feedback notes. Each needs a comparison against the application source and its tests before the section counts as verified.],
  )

  #section(title: "Composition applications", lead: "Each application is a separately compiled consumer with its own domain types, policies, startup, and shutdown. Scripted peers expose deterministic failure paths without production credentials.", body: [
    #entity(id: "composition-application", title: "Composition application", description: [One executable consumer demonstrating a complete application task across selected package authorities.], kind: "aggregate", owner: "Oversight", lifecycle: "stateful", domain: "composition", tint: "teal")[
      #attribute(name: "Scenario contract", type: "Named task and observable outcomes", provenance: "authored")[The ordinary task, advanced case, native values and failure cases the consumer establishes.]
      #attribute(name: "Package configuration", type: "Public typed configuration values", provenance: "authored")[The participating packages and policies chosen by the application.]
      #attribute(name: "Evidence", type: "Observed assertions and outcomes", provenance: "observed")[Results of actually executed scenarios, with toolchain and environment limits attached to the claim.]
      #relates(cardinality: "1 : n")[A composition application exercises multiple package authorities, each of which may participate in several applications.]
    ]
    #subsection(title: "Session replay")[
      #answers(title: "Application-owned cart reconstruction",
        responsibility: [Demonstrate portable recording and pure reconstruction without a browser, database or native shell.],
        interface: [The separate public consumer under `apps/session_replay` supplies Cart, Message and CartError types, a pure reducer, an explicit session contract and elapsed times.],
        interactions: [The application accepts positive additions/removals without a negative cart quantity, then records each accepted message. Retrace numbers entries and reconstructs state. The application may resume at a trusted checkpoint and append further accepted messages.],
        invariants: [Only accepted state transitions enter the stream. Replay runs the same pure reducer and performs no external effects. A failed step leaves the previous player available. An in-memory checkpoint is not proof of durable persistence.],
        failure: [Missing entries and incompatible contracts are refused explicitly. Invalid quantities and removal beyond the cart retain native domain errors; the application can replay a corrected contiguous sequence or start from a trusted later checkpoint.],
      )
      #behavior(title: "Accepted cart messages reconstruct the same state", area: "Session replay", level: "boundary")[
        #given[A safe initial cart and its accepted messages, or a trusted checkpoint and the accepted messages following it.]
        #when[The application reconstructs the contiguous stream with its matching contract and pure reducer.]
        #then[The reconstructed cart equals the application's recorded cart at the same cursor.]
      ]
      #behavior(title: "Replay refusal preserves a recovery point", area: "Session replay", level: "boundary")[
        #given[A replay encounters a gap, incompatible contract or a message refused by the cart reducer.]
        #when[The consumer attempts reconstruction.]
        #then[It receives a typed failure without advancing the previous player, so it can retry from that recovery point with valid input.]
      ]
      #points([This consumer establishes core behavior only. Retrace owns the maintained basic browser and advanced Tauri examples and their separate UI, delivery and storage evidence.])
      #adr(16)
    ]
    #subsection(title: "Checkout")[
      #answers(title: "Checkout authority and recovery",
        responsibility: [Accept orders, reserve stock, charge payment, book shipment and enqueue receipts.],
        interface: [Order placement and lookup for an authenticated customer, with native order/receipt/error codecs. Every placement is durable: it records the pending order and admits its checkout job, and the client reads the outcome from the order. Every request carries a bearer token that the application's configured table resolves to one customer, or it is refused with 401. A placement carries a SKU, quantity, address and a payment token that the payment provider issued to the customer; it carries no amount and no card number, and a body with any other field is refused. An order id is 1 to 64 ASCII letters, digits, `.`, `_` or `-`, starting with a letter or digit; any other id is refused before pricing. Provider keys derived from it are sent as one percent-encoded path segment.],
        interactions: [Saga orders effects and undo; HTTP Gun calls scripted payment/shipping peers; Grind delivers durable runs and receipts; saga_postgres and application rows use the shared pool.],
        invariants: [The server prices every order from its catalog (unit price times quantity) before the saga starts; the charged amount never comes from the client. Grind job rows, Saga checkpoints and application rows hold the payment token, never a card number. An order belongs to the customer who placed it; another customer reads it as absent. The client's order id is that customer's own idempotency key, scoped to the customer: a repeated placement returns the existing order, and the same customer's reuse with a different SKU or quantity is refused as a conflict. Neither runs the saga again. Another customer's placement under the same id is a separate order with its own reservation, provider keys and jobs, so the answer never reveals whether the id is in use. Order insertion, durable-job admission and recording the job on the order share one application transaction. Confirmation and receipt admission share a transaction. Stable destination keys and explicit unknown_when policy preserve payment uncertainty.],
        failure: [Known failures compensate in reverse completion order. Lost driver ownership permits checkpoint resumption; requested job cancellation is translated into durable Saga cancellation and rollback. A job reports only an outcome the order row holds: when the row cannot be written, the job snoozes and repeats the write from the saved Saga outcome. A supervised sweeper resolves an order pending past a configured age whose job ended or that has no job: it records the saved Saga outcome, rejects an order whose Saga never started, and otherwise holds it for reconciliation; it never runs a Saga step (#adr(43)). Response bodies carry a stable error code and a message built from order facts; driver and transport detail goes to the log.],
      )
      #points([Checkout's bearer table, configured through `app.Config`, stands in for a verified credential; the Protected MCP service shows token verification. The order API relies only on one authenticated customer id per request, resolved before the body is read.], [The application owns payment/shipment reconciliation and release policy. A job retry alone cannot decide whether stock or money should be restored.], [Every process the application owns runs under one root supervisor with two groups. The observation group (Sinal forwarder, telemetry collector) restarts each child alone, because an absent observer only drops events. The service group starts the provider client, Grind with the shared pool, the order API listener and the sweeper in that order and restarts a failed child together with those started after it. Application code holds names, so a handle taken before a restart addresses the replacement. A restart restores processes only: jobs and sagas resume from PostgreSQL and the collector starts empty. The scripted providers stand in for external services and stay outside the tree.], [Source owners: `apps/checkout/src/checkout/workflow.gleam`, `orders.gleam`, `jobs.gleam`, `sweeper.gleam`, `gateway.gleam`, `db.gleam`, `customers.gleam` and `web.gleam`.])
    ]
    #subsection(title: "Financial recovery")[
      #answers(title: "Payment evidence across independent durable records",
        responsibility: [Retain application financial intent, reservations, payment evidence and local postings while coordinating recoverable execution and job delivery.],
        interface: [A separate public consumer under `apps/financial_recovery`, with native operation identifiers, payment requests, outcomes and errors. Its test entry runs against disposable PostgreSQL and a scripted loopback payment provider.],
        interactions: [The payment record owns financial facts. Saga owns the step checkpoint and interrupted-effect resolver. Grind owns delivery and attributed replay authorization. HTTP Gun supplies exchange evidence without inferring provider execution.],
        invariants: [A stable business operation identity survives job and receipt pruning. Reservation remains held while the payment result is unknown. Accepted evidence and local posting are idempotent by business identity. Re-entering a completed operation does not send another payment or post again.],
        failure: [A lost response or unavailable lookup leaves an unresolved payment. An interrupted Saga action uses its resolver before another effect is permitted. A completed unresolved Saga outcome is retained as such; coordinator replay does not turn it into an interrupted action.],
      )
      #md-table(4, (
        [*Record*], [*Owner*], [*Stable identity*], [*Authority*],
        [Payment operation], [Application], [Business operation identifier], [Intent, reservation, evidence and posting],
        [Workflow execution], [Saga], [Run and effect identifiers], [Admitted actions, checkpoints and interrupted-step recovery],
        [Delivery], [Grind], [Submission, job and attempt identifiers], [Scheduling, acknowledged outcome and attributed resolution],
      ))
      #points(
        [The consumer uses one application-configured Grind pool; application queries and saga_postgres borrow it. Startup applies all required schemas before admitting jobs. Shutdown stops drivers and borrowers before the pool.],
        [READ COMMITTED admission locks known account rows in a deterministic order and atomically records financial intent, reservation and job insertion. The locking protocol protects the invariant that balance is at least reserved and reserved is not negative for those known rows; it does not cover arbitrary predicates, new account sets or writers that bypass the protocol, and it is not a universal replacement for SERIALIZABLE isolation. A second admission over a locked account waits, then is refused with an insufficient-funds failure that leaves no operation or job.],
        [A #term("term-business-identity") identifies one payment operation; Saga and queue identities derive from it. Reuse with changed intent is refused as an identity conflict, and admission of a completed operation returns the retained result before Saga or Grind is consulted. The provider lookup encodes the identity as one path segment while records and the idempotency header keep it unchanged. An unconfirmed outer transaction preserves uncertainty: the caller reads the application record or retries admission under the same identity and never generates a replacement.],
        [The coordinator holds every non-completed Saga outcome for inspection, so a held job may carry a known refused effect as well as an unknown effect. The retained Saga outcome is inspected before an operator decision is chosen.],
        [A caller retaining SERIALIZABLE isolation receives Grind's typed refusal for `submit_in`. An application outbox can atomically record dispatch intent with its business transaction and submit separately under a stable operation key. It requires explicit dispatch, retry and retention ownership rather than an implied atomic cross-transaction enqueue.],
        [An audited AuthorizeReplay command permits another coordinator delivery only where cancellation policy allows it. The coordinator resumes the same durable execution and resolves interrupted effects from authoritative evidence; the authorization does not itself permit another payment request.],
        [A provider lookup must distinguish confirmed completion, authoritative non-execution and insufficient evidence. An unavailable lookup or a non-authoritative absence does not release a reservation or authorize another external effect.],
        [A local posting transaction and the later Saga checkpoint remain separate commits even when they use the same database. The posting record supplies recovery evidence; the consumer does not add a second Saga storage protocol.],
        [For a finished Unresolved execution, application reconciliation binds the retained coordinator job and validates its native input against financial intent. Positive provider evidence permits one transaction to record the evidence, posting and attributed reconciliation decision. Unavailable, absent, malformed or conflicting evidence cannot release the reservation. The provider contract supplies no authoritative non-execution proof.],
        [The coordinator's business obligation is a confirmed payment and local posting. After the application settlement commits, attributed Grind confirmation records that obligation's fulfillment without changing the original Saga report. Cancellation does not prevent recording an executed payment; reconciliation never initiates another payment or a refund.],
        [A #term("term-reconciliation-decision") binds one job, operation, actor, reason and accepted reference under one decision identity. Exact retries reuse the committed decision without another lookup. Pending application records permit bounded discovery with a decision-identity cursor and resumption by decision identity; the caller owns authorization, scheduling and retention. A blocked record does not hide later records, and no recovery service starts implicitly.],
        [After financial settlement, queue confirmation and its local acknowledgment share one short caller-owned READ COMMITTED transaction through Grind's borrowed resolution API. A failed local acknowledgment rolls back queue resolution; a committed acknowledgment survives queue pruning under application retention. A lost outer commit reply requires application readback or resumption by the same decision identity. Investigation remains outside this transaction, whose locks last until commit or rollback. Missing queue history and separate operator resolutions remain explicit errors; neither creates another delivery or fabricates acknowledgment. See #adr(12).],
        [The scripted provider owns independent payment evidence and submission counts. Process barriers expose effect/checkpoint gaps. Loopback lost-response evidence establishes HTTP delivery behavior, not TLS or live-provider qualification.],
      )
      #behavior(title: "Financial admission commits with delivery", area: "Financial recovery", level: "boundary")[
        #given[An application admits a payment operation inside a supported transaction.]
        #when[The transaction commits or rolls back after job insertion.]
        #then[Financial intent, reservation and job admission become visible together or remain absent together.]
        #then[An incompatible reuse of the business identity is refused without another reservation.]
        #then[Competing admissions over the same locked accounts cannot reserve more than their available balance; refusal leaves no partial operation or delivery.]
      ]
      #behavior(title: "Payment execution checks application intent", area: "Financial recovery", level: "boundary")[
        #given[A caller invokes the coordinator through Saga or Grind.]
        #when[The transfer effect checks the application's payment record.]
        #then[Missing or incompatible intent prevents a provider submission.]
        #then[Retained completion evidence supplies the known result without another provider submission.]
      ]
      #behavior(title: "Interrupted payment recovery preserves uncertainty", area: "Financial recovery", level: "boundary")[
        #given[A payment action is interrupted after the provider may have executed it and before Saga checkpoints its result.]
        #when[The replacement coordinator cannot obtain authoritative provider evidence.]
        #then[Saga recovery remains suspended and Grind exposes an uncertain job outcome.]
        #then[The application retains the reservation and does not submit another payment.]
      ]
      #behavior(title: "Authorized delivery resolves before another effect", area: "Financial recovery", level: "boundary")[
        #given[An interrupted payment has authoritative completion evidence and no pending cancellation.]
        #when[An attributed resolution authorizes delivery of its coordinator again.]
        #then[The same Saga execution resolves the interrupted action and the application posts the known payment once.]
        #then[Repeated evidence or completed-operation re-entry does not send another payment or create another posting.]
      ]
      #behavior(title: "Local posting survives a missing checkpoint", area: "Financial recovery", level: "boundary")[
        #given[The posting transaction commits before Saga checkpoints step completion.]
        #when[The executing process dies and another coordinator recovers the same operation.]
        #then[The resolver discovers the committed posting and supplies its result.]
        #then[The posting callback is not repeated.]
      ]
      #behavior(title: "Cancellation preserves financial uncertainty", area: "Financial recovery", level: "boundary")[
        #given[A payment effect is unresolved.]
        #when[Cancellation and its uncertain worker acknowledgement arrive in either order.]
        #then[The job's uncertainty and evidence remain queryable and its cancellation intent prevents replay authorization.]
        #then[The application retains its reservation until explicit financial reconciliation settles the operation.]
      ]
      #behavior(title: "Business identity outlives queue retention", area: "Financial recovery", level: "boundary")[
        #given[A payment operation and posting are complete and the old terminal job and its receipts have been pruned.]
        #when[The application receives the same business operation again.]
        #then[The application returns its retained result without another payment or posting.]
      ]
      #behavior(title: "Finished uncertainty admits application settlement", area: "Financial recovery", level: "boundary")[
        #given[A coordinator job is uncertain and its Saga has a saved Unresolved report.]
        #when[An authorized application reconciliation obtains authoritative payment completion evidence.]
        #then[Evidence, one local posting and an attributed decision commit together before delivery is reported as confirmed.]
        #then[The original Saga report remains unchanged; repeated or concurrent identical decisions cannot post or submit the payment again.]
        #then[A missing, malformed or conflicting confirmation leaves the reservation held. A posting failure rolls back the application settlement and cannot produce a confirmed delivery outcome.]
      ]
      #behavior(title: "Reconciliation resumes between independent commits", area: "Financial recovery", level: "boundary")[
        #given[An application settlement committed before the reconciler process stopped.]
        #when[The caller discovers the pending decision and resumes it.]
        #then[The retained decision supplies the exact attributed delivery resolution without another provider lookup or financial effect.]
        #then[Delivery resolution and the local acknowledgment become durable together; rollback preserves the pending decision and uncertain delivery.]
        #then[An already committed acknowledgment remains readable after delivery pruning.]
        #then[Missing delivery history retains an explicit pending acknowledgment and the settled financial facts.]
      ]
      #behavior(title: "The application retains its isolation choice", area: "Financial recovery", level: "boundary")[
        #given[The application supplies a SERIALIZABLE transaction to Grind admission.]
        #when[The consumer attempts `submit_in`.]
        #then[The typed unsupported-isolation result is preserved and the application transaction is not silently weakened.]
      ]
      #adr(10) #adr(11)
    ]
    #subsection(title: "Webhook delivery")[
      #answers(title: "Webhook delivery policy",
        responsibility: [Fan application events out to active tenant subscriptions as signed durable deliveries.],
        interface: [Subscription/event operations authenticated by a per-tenant API key, and a contextual Grind worker with a stable delivery identity.],
        interactions: [Application rows and enqueue share a transaction. HTTP Gun applies per-tenant destination views; Grind executes explicit retry/snooze/discard policy.],
        invariants: [The caller's API key, never the request, names the tenant; registration, publishing and reads act for that tenant only. The same delivery id signs and identifies every retry and is the receiver's idempotency key. Registration and delivery use destination policy; delivery re-reads subscription configuration so disablement and key rotation are effective.],
        failure: [Successful status can settle delivery despite an oversized unused body. Rate limits snooze within the cap; gone/unsafe destinations disable subscriptions; retryable transport/server failures consume bounded attempts. An attempt settles only once its record, and a disablement, commit together; a failed write retries the attempt (`Unrecorded`), and the receiver deduplicates a request it already processed.],
      )
      #points(
        [Destination policy is per tenant tier on one HTTP client. A public tenant reaches public addresses only and every DNS answer is checked; the internal tier reaches allowlisted loopback host entries. Registration applies the same policy value, so a refused address is rejected before any delivery.],
        [A response body beyond the read limit keeps its success status, so delivery settles once. A rate-limit response snoozes for the advised interval up to a configured cap and then consumes an attempt.],
        [Worker tests replay recorded refusals and body-limit failures from cassettes without a receiver, and a request that skips the tenant's client view is refused before sending.],
        [The scripted receiver refuses a signature whose timestamp is outside a tolerance window and acknowledges an already processed delivery id without running the endpoint again, so a retry or a captured copy is processed once. It bounds every request body before reading, whatever its framing.],
        [Event ids follow a fixed grammar and event bodies have a size limit, both enforced before anything is stored.],
      )
      Source owners: `apps/webhooks/src/webhooks/attempt.gleam`, `delivery.gleam`, `subscription.gleam`, `egress.gleam`, `tenant.gleam`, `receiver.gleam`, and `web.gleam`.
    ]
      #subsection(title: "Document extraction")[
      #answers(title: "Typed document extraction",
        responsibility: [Fetch bounded documents, obtain a typed invoice from a provider and persist the result.],
        interface: [Batch job submission and native Invoice/LineItem/Currency values with semantic validation.],
        interactions: [Separate HTTP clients carry document and provider policies. LLM Wire uses one Blueprint codec for structured output; small adapters reuse the codec for the Grind output and database values. The Grind job payload uses a codec generated from a typed definition, checked against it by the tests (#adr(41)).],
        invariants: [Document content, declared length and collected bytes are bounded before model input. Unsupported content and invalid invoices do not become successful stored outputs.],
        failure: [The application translates fetch, provider, validation and storage failures into retry, snooze or discard. Provider advice does not directly own job policy.],
      )
      Source owners: `apps/extractor/src/extractor/invoice.gleam`, `document.gleam`, `document_job.gleam`, `generated/document_job_codec.gleam`, `llm.gleam`, `outcome.gleam`, and `jobs.gleam`.
    ]
    #subsection(title: "Support desk")[
      #answers(title: "Approved compensating refunds",
        responsibility: [Run a support agent whose refunds require an authorized approval and a compensating workflow.],
        interface: [Ticket/run operations, typed tools, typed Resolution, and approve/reject commands carrying checked proof.],
        interactions: [Fabric owns agent state and approval; Hellhound checks approver identity; Saga performs refund/ledger/notification; the consumer recipe retains full reports before mapping them.],
        invariants: [The proof comes from the configured verifier and required scope. Ticket correlation reaches model, tool, Saga and HTTP calls. Reopening a ticket converges on its run. The session names the authenticated customer; tools read only that customer's orders, and the workflow's first step refuses a refund of another customer's or undelivered order, of an amount beyond the total less earlier refunds, or of an amount already refunded on that order. The payment idempotency key names order and amount.],
        failure: [Unauthenticated, unauthorized and unavailable-verifier outcomes are separate. Unknown payment effects require reconciliation; failed notification triggers the workflow's compensation policy.],
      )
      Source owners: `apps/support_desk/src/support_desk/desk.gleam`, `approvers.gleam`, `refund.gleam`, `domain.gleam`, and the local Saga recipe.
    ]
      #subsection(title: "Tool hub")[
      #answers(title: "MCP in both directions",
        responsibility: [Let an agent call discovered MCP tools and expose agent execution as an MCP tool.],
        interface: [Relay declarations/calls, admitted dynamic contracts, Fabric invocation, and application recipes.],
        interactions: [The application starts the inventory peer it discovers. Relay carries idempotency/correlation metadata; Fabric owns durable keyed invocation.],
        invariants: [Dynamic schema rejection is explicit. The local peer's trusted read-only declaration is an application precondition, not a trust rule for arbitrary external peers. The agent's policy runs only tools declared read-only; a reservation or any undeclared tool waits for an operator approval, and no MCP route carries the operator credential.],
        failure: [Keyed disconnect can leave durable work inspectable; unkeyed cancellation stops its owned invocation. Tool failure and uncertain delivery remain separate from a completed protocol exchange.],
      )
      Source owners: `apps/tool_hub/src/tool_hub.gleam`, `assistant.gleam`, `relay_discovery.gleam`, `relay_run.gleam` and `relay_serve.gleam`, and `relay_tools.gleam`.
    ]
    #subsection(title: "Protected MCP service")[
      #answers(title: "Authenticated tools and durable reports",
        responsibility: [Serve MCP tools for authenticated principals and delegate long report work to jobs.],
        interface: [Browser login, bearer-checked MCP requests and report submission/readback through public app routes.],
        interactions: [Hellhound supplies token validation/introspection; Relay owns protected-resource admission; the app derives principal and tenant policy; Grind owns report delivery.],
        invariants: [Token issuer/audience/scope checks precede tool business effects. Application ownership of report data remains distinct from a valid token.],
        failure: [Missing permission is a refusal, not a provider outage; unavailable verification does not admit the request. Job failures remain typed at readback.],
      )
      #points(
        [The login asks for the resource of the MCP endpoint, and the provider issues access tokens whose audience is that endpoint. Local validation checks signature, type, issuer, audience and expiry; introspection is an alternative mode that also reaches the provider. A revoked token that local validation accepts is an explicit limit of local mode.],
        [A job owned by another user answers exactly like a missing job.],
        [The browser receives its access token only from a POST that carries the signed same-site session cookie, answered `no-store`; a GET is refused so the token stays out of history and logs. The scripted browser verifies the provider's certificate against the provider's own root, and the client secret comes from configuration or from random bytes generated at boot, never from source.],
      )
      Source owners: `apps/secure_mcp/src/secure_mcp/auth.gleam`, `tools.gleam`, `reports.gleam`, and `web.gleam`.
    ]
    #subsection(title: "Email portal")[
      #answers(title: "Delivery, inspection and application sessions",
        responsibility: [Retain a complete email sign-in recipe under apps/email_portal using public Correio contracts.],
        interface: [Application-native account and session types, explicit challenge request and confirmation operations, capture checkpoints and the standard Gleam HTTP mailbox handler.],
        interactions: [Correio's memory store owns atomic challenge state. Capture retains local mail. The application owns both runtimes, its account policy, pending verification evidence and idempotent #term("term-session-publication").],
        invariants: [The mailbox route is explicitly configured for development. The challenge HMAC key comes from configuration or from strong random bytes generated at boot, never from source, and an all-zero key is refused. Pending values and confirmed evidence are not application sessions. A disabled or changed account cannot receive a session. Repeated publication of one verification identity returns the same session. Mail for one challenge has a stable identity: a mail built again for the same challenge is the same message.],
        failure: [Delivery refusal, unknown delivery, invalid confirmation and failed publication remain distinct application outcomes. Publication recovery uses retained evidence and rechecks current account policy.],
      )
      #points([The ordinary flow takes a checkpoint, requests delivery, inspects the resulting message through the mailbox handler, explicitly confirms its secret and reads the application session. Advanced use configures a different mount path and challenge policy with email codes.], [Tests exercise separate consumer compilation, actual capture and memory runtimes, and in-process HTTP handler requests. They do not claim browser navigation, network transport, durable session storage or production authentication policy. Correio owns its separate browser, transport, database and upstream-oracle evidence.], [Detailed library design remains in the Correio repository. Oversight owns this composition and its scenario assertions. #adr(17)], [Session state in this application is local and sequential. A production publisher needs durable atomic idempotency and an application-owned session credential, and pending evidence belongs to this service context and is never accepted from untrusted clients or other application instances.])
      #behavior(title: "Mailbox inspection grants no session", area: "Email portal", level: "boundary")[#given[A sign-in request has delivered a challenge into the development capture.] #when[The application inspects the mailbox and message.] #then[The challenge remains available for intentional confirmation.] #then[No application session exists before successful confirmation.]]
      #behavior(title: "Session publication recovers confirmed verification", area: "Email portal", level: "boundary")[#given[Challenge consumption has succeeded but application session publication failed.] #when[The application retries publication with the retained verification evidence.] #then[Current account policy is checked again.] #then[Publication creates or recovers one session without a second challenge consumption.]]
    ]
    #subsection(title: "SSO portal")[
      #answers(title: "Durable login custody in a web application",
        responsibility: [Maintain browser sessions and call a protected billing resource with recoverable token custody.],
        interface: [Login/callback/logout routes, application session cookie, and native principal/account views.],
        interactions: [Hellhound owns transactions and token custody; the application implements Hellhound's conditional sealed-record writes on PostgreSQL and separately manages its browser session. HTTP Gun performs resource calls.],
        invariants: [The application does not implement a second refresh state machine. Custody records and browser session references have separate owners and lifetimes. A browser session row carries its own expiry, matching the cookie lifetime; lookup refuses and deletes an expired row and sign-in sweeps expired rows, so a copied cookie does not outlive it. Redirects back to the portal, including the post-logout redirect, use the configured public origin, never the request `Host`. Guarded consumption checks version and database wall time under row ownership after lock waiting; validity and storage retention remain separate.],
        failure: [The application may refresh once after a resource refusal and recover uncertain publication once, then maps Hellhound's typed action to user-visible decisions. Storage uncertainty is not treated as definite non-action. Listener startup refusal returns a recoverable error without terminating its caller. Listener shutdown and caller exit retire the owned Mist subtree. The portal's listener binds an OS-assigned port before Hellhound starts and keeps it until the portal stops; it answers 503 until its routes are installed, so the address in Hellhound's `redirect_uri` is never released while the portal runs.],
      )
      #points(
        [Hellhound's stored records are sealed with an application-held key and hold nothing readable. The sealing key and the cookie-signing secret come from the environment at start-up, validated (a 32-byte sealing key that is not all zero, a secret of at least 64 characters), and a missing or invalid one stops startup, so stored custody and signed cookies survive a restart and every node shares them. A changed key is not a rotation: records sealed under the old key are unreadable and kept for an operator, and their holders sign in again. The PostgreSQL adapter implements Hellhound's explicit write conditions: a guarded write locks the row, checks its version and samples database time before updating, and a failed commit acknowledgement remains an unknown outcome.],
        [A Hellhound restart installs a new handler on the same listener and address. Listener shutdown waits for the owning actor to retire the listener subtree, allowing a bounded interval for child cleanup and failing explicitly on timeout. #adr(47)],
      )
      #behavior(title: "Listener startup refusal preserves its caller", area: "SSO portal", level: "boundary")[#given[Another listener already owns the requested address.] #when[The application attempts to start its listener.] #then[Startup returns an error without terminating the caller.] #then[The caller can start and stop a listener at an available address.]]
      #adr(18)
      Source owners: `apps/sso_portal/src/sso_portal/hellhound_records.gleam`, `keys.gleam`, `session_store.gleam`, `web.gleam`, `billing_api.gleam`, and `server.gleam`.
    ]
    #subsection(title: "Durable research and publication")[
      #answers(title: "Independent delivery, conversation and publication",
        responsibility: [Resume research across restarts and publish its result through a compensating workflow.],
        interface: [A Grind worker starts or resumes a Fabric agent with search/read tools, a Lua tool that may call both, a drafting sub-agent and a model-managed view, then drives a durable Saga publication workflow.],
        interactions: [Fabric persists conversation and tool results; Grind schedules delivery; Saga owns publication effects; their PostgreSQL adapters share application resources. `fabric_sandbox` holds each run's Lua workspace in memory and copies the parent's workspace into the drafting sub-agent's.],
        invariants: [A fresh driver resumes durable state rather than replaying an arbitrary closure. Read-only tool replay is explicit. The read policy compares the parsed URL's scheme, host and port with the library's and its path segment by segment; a dot segment, an empty segment or a percent-encoded separator is denied. A read called from Lua passes the same policy as the model's and is recorded under the Lua call. Publication keys and provider readback settle external effects.],
        failure: [Transient driver/store conflicts snooze; domain failures follow application retry policy; unresolved publication becomes Uncertain. The job reports an outcome only once the research row holds its state; a failed row write snoozes the job, whose next delivery resumes the run and the saga and writes the row again. Unexpected approvals fail explicitly. Cancellation reaches the agent/model and publication workflow without proving that every external effect was undone. A workspace does not outlive its node: a run resumed elsewhere starts its next Lua call from an empty workspace, which the call's result states.],
      )
      #points(
        [A rejected publication is definite only when its draft-deletion undos succeed; a failed cleanup remains uncertain. Draft deletion is idempotent and accepts an already-deleted draft.],
        [On interruption, creation looks up its idempotency key. Upload and publication read the draft's committed state: an uploaded or live draft proves upload, and a live draft with its address proves publication. Missing, malformed or unavailable readback cannot exclude a late commit and never authorizes another mutation. The application requires this readback contract from its publisher; idempotence alone is not evidence that an earlier operation was never sent.],
        [Publication carries a step version and a versioned error codec. A checkpoint written under an earlier step version fails closed as incompatible, including a finished failure, because the earlier error lost effect evidence that its text cannot restore. Such records are reconciled from provider evidence before an operational migration; they are neither deleted nor relabeled as retryable.],
      )
      #points(
        [The sandbox and its in-memory persistence start under the node's supervisor before Grind. The job releases an ended run's sub-agent workspaces, then the run's own; when a completed run's record cannot be read it releases none and snoozes, and a sandbox that is down holds nothing to release. A cancelled job is not delivered again, so the row records the cancellation first and the release runs once, best-effort: when the cancelled run's record cannot be read, its workspaces stay in the sandbox, within its limits, until the node restarts. The researcher's status line reports the view's size and the run's tokens with the share read from the provider's cache, without times.],
      )
      #points(
        [Scripted model runs on a disposable PostgreSQL verify the sandbox rules: Lua code calls search and read through the agent's policy, writes notes, and a drafting sub-agent reads them from its copied workspace; a cancelled job reaches its run and ends its row cancelled, including when the run's record cannot be read for cleanup.],
        [These scenarios run on one live node. They establish no recovery of a Lua workspace after node loss: the workspace is kept in memory, and a restarted node's next Lua call starts empty while the durable conversation resumes.],
      )
      #adr(24) #adr(55)
      Source owners: `apps/research_agent/src/research_agent/jobs.gleam`, `app.gleam`, `publish.gleam`, `researcher.gleam`, `node.gleam`, and `wire.gleam`.
      #answers(title: "History-aware turn delivery",
        responsibility: [Demonstrate application-owned turn data across durable admission, Fabric execution and outcome incorporation.],
        interface: [A separate public consumer in the research application uses Grind transactional admission, Fabric history-aware keyed invocation, the leased PostgreSQL store and its registered recovery sweeper.],
        interactions: [The application transaction records a turn and its delivery together. Delivery supplies validated history and the current prompt to Fabric. The sweeper resumes admitted execution after process loss; an idempotent application transaction incorporates the native answer and generated messages.],
        invariants: [The stable principal and turn key identify execution; correlation and live context do not replace that identity. Retain the outcome until incorporation commits. A durable #term("term-applied-marker") prevents a later delivery from reinvoking an incorporated turn after Fabric pruning.],
        failure: [Working, suspension, uncertain execution, ended failure and refusal retain distinct application decisions. Lost incorporation acknowledgement requires readback or the same idempotent transaction. A shared connection proves no atomicity between the application transaction and Fabric's initial record.],
      )
      #points(
        [This consumer uses existing Grind delivery and Fabric recovery. It adds no application lease renewal, abandoned-run scanner or competing generic queue.],
        [A per-turn application graph may instead own incorporation as a declared operation with explicit idempotency and interrupted-effect recovery. It still needs the transactional admission bridge and does not imply a new PostgreSQL admission API.],
        [Deterministic model callbacks and disposable PostgreSQL establish public composition and tested process-loss behavior. They establish no live-provider or power-loss guarantee.],
      )
      #behavior(title: "Applied turns survive execution record pruning", area: "Durable research", level: "boundary")[
        #given[The application has incorporated an agent outcome and retained its applied marker.]
        #when[Delivery repeats after Fabric's settled run record is pruned.]
        #then[The application returns the incorporated result without starting another agent run.]
      ]
      #adr(13)
    ]
    #subsection(title: "Patient registration")[
      #answers(title: "A patient record from a conversation",
        responsibility: [Turn a contact's message into one patient record through the decision point `registration`, and confirm the registration to the contact once.],
        interface: [A webhook route `POST /inbound` and a JSON desk API: `GET /queue`, `POST /cards/:id/open`, `POST /cards/:id/verdict`, `POST /cards/:id/withdraw`, `GET /reviews`, `POST /cards/:id/review`, and `GET /pending`, which lists the messages still waiting for a recommendation, since when, and until when the model may still register them. A card route whose id is not a key answers `404 unknown_card`. Staff sign in through the clinic's OpenID provider with Hellhound (`GET /login`, `GET /auth/callback`, `POST /logout`). A desk request carries the desk session cookie, which holds Hellhound's signed session reference; the application's configured staff table maps the session's verified issuer and subject to one validator and the decision sets that validator holds, or the request is refused with 401. A verified sign-in that the table does not name is signed out at the callback and refused with 403. Cookie-carrying requests other than `GET` must come from the desk's origin. A webhook delivery carries the channel's HMAC-SHA256 signature of its body, checked against the configured channel secret before the body is parsed, or it is refused with 401. With no sign-in or no channel secret configured, which is the default, the routes that need them refuse every request. Native `Inbound`, `Registration` and `Context` types; `Registration` is the point's output.],
        interactions: [One LLM Wire call with structured output recommends a record. The register job is the point's `decisions_postgres` trigger worker: each delivery is one `decisions.work`, which takes the message's open try from the record, runs the call on it as a `decisions_otp` isolated model try (`isolated.try`) with a deadline, outside any transaction, and settles the try. The application observes what each delivery did: only the delivery that wrote the recommendation emits the `recommended` event, so a redelivery that finds the message recommended emits nothing, and a delivery whose try failed emits `attempt_failed` with the try's number. The observer is best-effort: an event can be lost with its node, and it never changes the job. `decisions_postgres` supplies the storage port, the queue reads, the trigger's register job and the Grind workers that deliver wake-ups and settlement notices. Grind owns the one pool and delivers the register and confirm jobs. HTTP Gun calls the scripted model provider and messaging provider; Hellhound verifies staff logins at the scripted OpenID provider; Wisp and Mist serve the desk; Sinal carries the application's events. Start-up migrates the tables on a pool of its own, builds the store from Grind's name and the desk over its port, registers the workers, starts Grind, and then sweeps, so that every pending wake-up and undelivered settlement notice has a job.],
        invariants: [The occurrence key is derived from the message id, or from its SHA-256 digest when the id exceeds 200 bytes or holds U+0000. One admission transaction supersedes the contact's pending occurrences (`happened`, which first takes the library's lock on the contact, so admissions about one contact run one after the other), keeps the message, and admits its trigger (`trigger.submit`): it records that a recommendation is expected for its key within `recommend_within` of its arrival, 30 minutes by default, and within the message's tries, four by default, and admits the register job. A delivery after the recommendation, or after the expectation ended, runs no model. A model try for a message that a newer message superseded settles on a key that ended `Superseded`, and a late recommendation for it finds the key ended (`OnceEnded`); neither writes anything. The gated tool inserts the patient row in the releasing transaction. Its guard refuses a contact whose phone already names a patient. The release check refuses a missing birth date, missing consent, and a corrected phone that names another patient. A unique phone constraint backs both. The desk opens a card only for a validator who may decide it. The card shows the context through the reader the model used and marks each read whose revision changed.],
        failure: [A failed model try is recorded on the message's record. With tries left the register job snoozes for `retry_after`, without spending a Grind attempt, and its next delivery makes the next try; a message the store fails to read is such a failed try. A contended store snoozes the job too, after two seconds, against the same snooze limit. The application refuses to start with more tries than the job's snooze limit allows, so failed tries alone never reach it, even for a message admitted under an earlier configuration; a store contended long enough can reach it before the last try, and the key is then abandoned instead of given up; Grind counts attempts only for a refusal worth backing off from and a try that raised, each retried after `retry_after`. A message that is not kept has nothing to register: its try abandons the key, and the job ends done. The trigger ends the message's key with the register job: when the job ends for good (when its counted attempts are spent; set aside by a refusal no delivery changes; or with its lease replays used up, then in Grind's settlement transaction) it abandons the key with the reason, so the message leaves `GET /pending` at once. An abandon the store fails there leaves a key still open to lapse at `recommend_within`. The last try's failure, or a failure that another run of the same call cannot change, gives the expectation up with that failure (`GaveUp`), whatever tries are left; a message not registered within `recommend_within` lapses when its wake-up ends the expectation. Either way no card is opened and the message leaves `GET /pending`. A desk verb on a record that ended before it began answers `410` with a code for how it ended: `superseded`, `deadline_passed`, `given_up`, `abandoned` or `recalled`. A guard or release check refuses with `Refuse` for a judgment about the release: the refusal is recorded and the occurrence keeps waiting. One whose query failed answers `Unsure`: the release rolls back, nothing is recorded as refused, and the desk API answers `503 try_again`. A confirmation whose answer was lost is reported uncertain and settled by a lookup under the release key; a send the provider refuses is reported as not performed. An admission that waits longer than the store's lock wait for the contact ends as contention and keeps nothing, and the webhook answers `503 try_again` so that the channel delivers the message again.],
      )
      #points(
        [The settlement follower admits the confirm job, keyed by the release key, in the transaction that delivers the settlement notice, and only for a released occurrence. Every delivery of that job looks the message up by the release key before sending, and the send carries the release key as its idempotency key.],
        [Every provider exchange is a #term("term-model-exchange"), stored before its answer is used, including an undecodable answer. Replay over the recorded exchanges answers an unchanged request without transport. A changed prompt stays unanswered until a live rerun records new exchanges.],
        [Policy versions are rows of an application table. The desk reads the newest version in each verb's transaction, and publication requires the library's publishability check. Version 1 asks reception and, after 30 minutes waited, reception or the manager. Version 2 lets a confident, complete and consented record with an accepted insurer and no similar patient proceed after an undo window of 10 minutes, samples 20 in a hundred of those for the manager's review, and asks the manager about a possible duplicate. During the undo window reception may withdraw the registration, and a newer message from the contact supersedes it. A #term("term-promotion-gate") over the record's tally publishes version 2 only above a minimum number of judged occurrences and a minimum agreement.],
        [Identity is the verified OpenID login, never a field the client writes; the staff table in the application's configuration is the authorization policy. Custody is Hellhound's in-memory default, so a restart ends every desk session and staff sign in again. The webhook signature covers the body only; a repeated delivery is a duplicate by message id and admits nothing.],
        [Source owners: `apps/clinic_registration/src/clinic_registration/domain.gleam`, `llm.gleam`, `desk.gleam`, `jobs.gleam`, `store.gleam`, `messaging.gleam`, `evaluation.gleam` and `web.gleam`.],
      )
      #behavior(title: "A corrected registration is released once and confirmed once", area: "Patient registration", level: "boundary")[
        #given[Policy version 1 asks reception about a registration the model was unsure of.]
        #when[A receptionist corrects the birth date on the card.]
        #then[One patient row holds the corrected date, names the receptionist and carries the occurrence id.]
        #then[One confirmation is sent under the release key and the reported effect is performed.]
      ]
      #behavior(title: "Concurrent deliveries admit one registration", area: "Patient registration", level: "boundary")[
        #given[The same message is delivered twice at once.]
        #when[Both deliveries are admitted.]
        #then[One is admitted and one is a duplicate: one message row, one occurrence, one register job and one model call.]
      ]
      #behavior(title: "A card shown before a correction is refused", area: "Patient registration", level: "boundary")[
        #given[A policy needs two approvals from reception, and a receptionist corrects the record after another opened the card.]
        #when[The other receptionist approves on the earlier card.]
        #then[The desk answers `409 stale_card` and the occurrence keeps waiting.]
        #then[The reopened card shows the correction, and an approval on it releases the corrected record.]
      ]
      #behavior(title: "A refused release registers nobody and stays on the record", area: "Patient registration", level: "boundary")[
        #given[Another patient with the contact's phone is inserted while the card is open.]
        #when[A receptionist approves.]
        #then[The desk answers `409 not_registered`, no patient row exists for the contact, and the occurrence keeps waiting with one recorded refusal.]
      ]
      #behavior(title: "A worker killed after the model answered recommends once", area: "Patient registration", level: "boundary")[
        #given[The register worker is killed after the model answered and before the recommendation committed.]
        #when[Grind delivers the job again after its lease expires.]
        #then[One occurrence awaits a verdict and no failed attempt is recorded.]
      ]
      #behavior(title: "A message overtaken by a newer one leaves one card", area: "Patient registration", level: "boundary")[
        #given[A contact sends a second message while the model is still answering the first.]
        #when[The first model call finishes after the second message was admitted.]
        #then[The first message's record is superseded before it began, and reception is offered only the second message's card.]
        #then[A recommendation sent for the first message finds its record ended as superseded and leaves it unchanged.]
      ]
      #behavior(title: "Two messages from one contact at once leave one expected", area: "Patient registration", level: "boundary")[
        #given[Two different messages from one contact are admitted by two processes at once.]
        #when[Both admissions commit.]
        #then[Both are admitted; one record is superseded before anything was recommended for it, and the remaining card's conversation holds both messages.]
      ]
      #behavior(title: "An admission that waits too long is delivered again", area: "Patient registration", level: "boundary")[
        #given[Another transaction holds the library's lock on the contact for longer than the store waits for a lock.]
        #when[The webhook receives a message from that contact, and later receives it again.]
        #then[The first delivery answers 503 and keeps nothing; the second is admitted and its occurrence awaits a verdict.]
      ]
      #behavior(title: "A registration accepted by the policy waits out its undo window", area: "Patient registration", level: "boundary")[
        #given[Policy version 2 accepts a confident registration and holds it.]
        #when[Eleven minutes pass on the store clock, or reception withdraws it first, or the contact sends a newer message first.]
        #then[After the window the policy releases it, the patient row names `policy v2`, and the confirmation is performed.]
        #then[A manager's withdrawal is refused and reception's succeeds; a withdrawn or superseded registration writes no patient row.]
      ]
      #behavior(title: "A wake-up whose job was lost is swept and delivered", area: "Patient registration", level: "boundary")[
        #given[An occurrence awaits reception with its escalation due in seconds, and the application restarts with none of its Grind jobs.]
        #when[The start-up sweep runs.]
        #then[It admits a job for each of the two pending wake-ups, and the escalation is delivered: the occurrence then waits for reception or the manager.]
      ]
      #behavior(title: "A message whose every try fails is given up", area: "Patient registration", level: "boundary")[
        #given[The model provider fails every call, and a message allows two tries.]
        #when[The register job makes both tries.]
        #then[The record holds two failed attempts and has ended given up with the second failure, before anything was recommended.]
        #then[A read of the occurrence answers that it ended before it began, the coverage counts one record given up before a recommendation, and the operator's pending list no longer holds the message.]
      ]
      #behavior(title: "A message with a try left stays pending", area: "Patient registration", level: "boundary")[
        #given[The model provider fails the first call, and the second try is due long after.]
        #when[An operator lists the pending messages.]
        #then[The message is listed with when it was received and a later instant by which the model may still register it.]
      ]
      #behavior(title: "A message that lapses leaves the pending list", area: "Patient registration", level: "boundary")[
        #given[The model provider fails the first call, the second try is due long after, and the message must be registered within two seconds.]
        #when[The two seconds pass.]
        #then[The message's wake-up ends its expectation at the deadline, with its one failed attempt, and the operator's pending list no longer holds it.]
      ]
      #behavior(title: "A register job without its message abandons its key", area: "Patient registration", level: "boundary")[
        #given[A message's registration is expected and the message is not kept.]
        #when[The register job is delivered.]
        #then[The try abandons the key: the record ends abandoned with why, before `recommend_within`, and the job ends done.]
      ]
      #behavior(title: "A redelivered register job reports nothing again", area: "Patient registration", level: "boundary")[
        #given[A message's registration is recommended and its `recommended` event emitted.]
        #when[The register job is delivered again, as after its lease expired.]
        #then[It succeeds without running the model, and no second `recommended` event is emitted.]
      ]
      #behavior(title: "A message id too long for a key is bounded", area: "Patient registration", level: "boundary")[
        #given[A channel message id of more than 300 bytes.]
        #when[The message is admitted.]
        #then[The occurrence id is the key built from the id's digest and is shorter than 255 bytes.]
      ]
      #behavior(title: "A lost confirmation answer is settled by lookup", area: "Patient registration", level: "boundary")[
        #given[The messaging provider sends the confirmation and answers after the client's deadline.]
        #when[The confirm job runs again.]
        #then[The reported effects are uncertain and then performed, and the contact received one message.]
      ]
      #behavior(title: "A promotion gate publishes a version only above its threshold", area: "Patient registration", level: "boundary")[
        #given[Six registrations were decided under version 1.]
        #when[The gate's thresholds are not met, and then they are.]
        #then[The stored versions stay at version 1, then version 2 is published and a confident registration is accepted by it and held for its undo window.]
      ]
      #adr(33) #adr(38) #adr(37) #adr(53) #adr(54)
    ]
    #subsection(title: "Payout desk")[
      #answers(title: "An agent's payout decided by people and paid once",
        responsibility: [Admit a support agent's payout tool call at the `payout` decision point, let finance decide it over MCP, pay a released payout once, and tell the seller only the #term("term-recorded-outcome").],
        interface: [Request admission through `app.request`, which answers a typed refusal for a request it does not take, and a seller's suspension through `app.suspend_seller`. The caller of `app.request` authenticates the requester; the application records `requested_by` as given (#adr(51)). Three Relay tools, `payout_queue`, `open_payout` and `decide_payout`, behind Hellhound bearer verification with the scope `payouts`. The card is the `decisions/view` document with its own codec. Native `Payout`, `Proposal`, `Cents`, `Reply` and recorded-outcome types. Grind workers for the agent run, the payment, reconciliation and telling.],
        interactions: [Fabric runs the agent with its runs in `fabric_postgres`, and the agent's policy hands the gated call over, which ends the run. The agent's three reads are declared as reads, so within one run a repeated question is answered from its first result. `decisions_fabric` derives the reads the model received from the ended run's record, and in one transaction the application keeps their content as evidence and settles the request's try with the handed-over call as an occurrence with those reads and the signals computed from them (`decisions_fabric.outcome`, #adr(48)). The call holds an amount and a reason, and the application writes the payout's seller and order from the request (#adr(49)). When the occurrence settles, a fresh follow-on run starts from the request's prompt with the recorded outcome in it and reads the world as it is then; the handed-over run is never continued. A consult handler asks the `risk` point first for a seller with a recent chargeback; the `risk` point's rule answers in the consulting transaction, recorded with an expectation of one try (`recommend_once`). `decisions_postgres` supplies the storage port and the wake-up and settlement workers. The settlement follower admits the payment or the telling. Saga reserves, pays and posts. Grind owns the one pool, which the record, Fabric, Saga and the application tables borrow. Start-up migrates every package's tables on a pool of its own, publishes the policies, refuses to go on while a stored amount is zero or less, starts Grind and the Fabric store, sweeps so that every pending wake-up and undelivered settlement notice has a job, and then starts the MCP listener.],
        invariants: [A request is taken only for an order that exists and whose seller is the request's seller; the check and the writes are one transaction, so a refused request records, expects and queues nothing. An `Unsure` answer, for a store that failed or a commit whose answer was lost, leaves it unknown whether the request was recorded, and sending the same request again is safe. A request is taken once per id: sent again as it was, it is taken again and changes nothing, its deadline included, and another request under a taken id is refused, whatever order it names, while the first stands. One request holds an order from the transaction that takes it until it ends unpaid, so a dispute is paid at most once: another request for that order is refused, two sent at once cannot both be taken, and a request that settles without a release, ends before its agent proposed, or is released and not paid frees its order (#adr(52)). The signal that the seller won the dispute is reported only when the order the model read is the request's seller's. The occurrence key is `payout:` followed by the request id, which is at most 64 bytes, so that the release key stays within the store's bound. A request id that holds U+0000 makes no key, and the request is refused (`IdNotAKey`). One transaction records the request and admits its payout's expectation with the agent job (`admit`): a payout is expected for its key by the request's deadline, 48 hours after the request unless configured, within the request's tries, twenty unless configured, and is decided by the same deadline (`decided_by`). Each delivery of the agent job takes the record's open try, and the try's number names the run it drives. A failed agent run, or a handed-over call that cannot be filed, is a failed try under the same key, and the next try starts a fresh run, so a run whose try failed is never driven or admitted again. Every request ends: with a payout, superseded, lapsed at its deadline, given up after its last try, or abandoned when its agent job ends for good. A payout carries the request's deadline, so it waits for finance until the earlier of that and the point's validity, which by default are the same 48 hours counted seconds apart. A call is filed only when every read it carries is a value its tool returns now, so a signal is never missing for a read that is on the record; a later try's run id has its own prefix with the number of failed tries before the request id, so no request id names another request's later run. The request is the occurrence's trigger, as it is its expectation's; the handed-over call's run and action are the occurrence's parent and explanation, written and read back in Fabric's text forms of an action reference and an action id, and a redelivered or replayed agent job reads the ended run again, calls no model and admits one occurrence. The recommendation is stamped with the recommender version that handed the call over, which the run records in its handover reason; filing, including a redelivered job that recovers the ended run, never stamps the version deployed now. The follow-on run's id is derived from the request, so a telling delivered again finds the run it started. A payout is for its request: the proposal has no field for a seller or an order, the application writes both from the request when it files the call, and the release check refuses a payout that stands for another seller or order than its request's. The queue and the card tell finance, with the reason, when the payout that stands is not for its request, before anyone approves it. So the signals the policy reads, the account the guard checks, the balance compared and the money paid are about one seller and one order. An amount to pay is above zero wherever it is written: the proposal, the payout and a correction hold a value that cannot be zero or less, and the instruction and reservation tables check it (#adr(50)). The application refuses to start while a stored payout, instruction, reservation or posting holds an amount of zero or less, naming each, until an operator repairs them; the read paths decode no such amount. The desk opens a card only for a validator who may decide it, so the requester gets none. The gated tool writes one payout instruction keyed by the release key in the releasing transaction. The release check compares the amount with the seller's available balance under a row lock and records the balance it compared. The Saga run identity and the provider's idempotency key derive from the release key. The seller is told once, only after the record states the outcome, and only that outcome. A read is named by its tool and its question as canonical JSON, and its content is evidence under that reference; a record written before the reads were derived from the run names a read by a bare id, and the card, the export and a replay read both.],
        failure: [A guard or release check answers `Refuse` for a judgment about the release, and `Unsure` when a database query failed. A refused release keeps the occurrence waiting with the refusal on the record; a release refused after a hold settles the occurrence as refused. An `Unsure` answer rolls the release back and records nothing as refused: a wake-up is delivered again, and the MCP tool answers "try again", as it does when the desk is busy. A provider timeout is reported uncertain, and a reconciliation lookup reports the payment without sending it again. A desk refusal's disposition chooses whether the job tries again or ends for good: one that may pass is a counted attempt, and one no delivery changes discards it. When the consulted `risk` desk refuses because its store is busy, the payout's desk returns that refusal, which says to deliver again; any other refusal of `risk` is reported as a failed consult. A proposing run that ends with an answer and no handed-over proposal, for a request with no payout, is a failed agent run too, kept with the answer's text. Each failed agent run is followed by a fresh run, so a request can cost up to its tries in runs, of at most six model turns each, unless its deadline ends it first; the request's text is in the prompt, so its writer can steer the model to answer instead of proposing and spend that much. A failed try with tries left delivers the agent job again without spending a Grind attempt (a snooze), after a backoff that grows with each failed try, and only once the record holds the failed attempt. Nothing else snoozes the agent job, and the last try's failure ends the key instead, so the job snoozes fewer times than the request has tries. The application refuses to start with more tries than the job's snooze limit allows, so that limit covers the tries of every request admitted, even under an earlier configuration, and never ends one. Anything else that keeps a delivery from an outcome, a store or Fabric that fails or a run still working at the drive's deadline, is a counted attempt, retried after the same growing backoff. The job's counted attempts, fixed when it is admitted, are one per try, for a run still working, plus a separate budget for an outage that does not depend on the tries; a run that stays working longer spends more, and a delivery that crashed is replayed after its lease expires, a bounded number of times. A request row the job cannot find discards the job; one it fails to read is a counted attempt. The agent job ends the request's key with it: when it ends for good (on its last counted attempt, when discarded, or with its replays used up) it abandons the key with the reason in the transaction that ends the job, and the settlement follower tells the seller at once that no payout could be proposed; the key does not wait for its deadline. When the desk refuses the abandon, the job does not end and Grind tries again; a key that was never expected has nothing to end. A job reports the seller told only once the reply is stored; a failed write snoozes the tell job, and a try that cannot be taken before the agent is driven is a counted attempt of the agent job. Deliveries that race to settle one run's failure record it once: they hold the same try, and the record keeps one failure per try's number. A handed-over call that cannot be filed is a failed attempt: one whose arguments are not a proposal (`Undecodable`), which a call that names a seller or an order, or an amount of zero or less, is not, one whose run recorded a read that is not a value its tool returns now (`ReadFailed`), as a run handed over before the reads returned plain values did, or one whose run holds two contents for one read (`Contradicted`), which a run of declared reads that only Fabric 0.8 touched does not. The record keeps it once under the request's key, as the try's failure in the admitting transaction, with its cause, and the job is delivered again as it is for a run that stopped; the next try starts a fresh run. The last try's failure gives the request up with that failure (`GaveUp`): the record ends with its attempts, the agent job completes, and the settlement follower tells the seller at once that no payout could be proposed (`not_proposed`). A request whose deadline passes first lapses through the record's own wake-up, or at the next try taken on it, and the seller is told it was not decided in time (`expired`); nothing was paid either way. A job delivered after the record ended finds it ended and completes without a run, and so does a failed try settled on a record that has ended. The review lists each request with no payout, with its failed attempts, the last cause and what ended it. A seller's suspension supersedes every pending payout to that seller, expected, waiting or held, in the suspension's transaction; nothing is released, and the seller is told the payout was superseded. A proposal for a payout superseded before the agent proposed settles on a record that ended `Superseded` and is not filed; its run already ended with the handover, so nothing is cancelled.],
      )
      #points(
        [The policy is data, version 2. A seller with a recent chargeback and no known risk consults `risk`; high risk needs two approvals from finance. From 500.00, two from finance approve, and after 60 minutes waited two from finance or one from the head of finance. A payout below 50.00 whose dispute the seller won, and which asks no more than the dispute the model read says the seller is owed, proceeds; the application reports whether it asks more as a signal computed from the proposed amount and that read, and a payout without the signal does not proceed by itself. Anything else needs one approval from someone in finance other than the requester, who may correct the amount to any amount above zero.],
        [The undo window is part of the policy: the rule that lets a payout proceed holds it, 5 minutes by default, and its decider or any holder of `finance` may withdraw it meanwhile. A new policy version changes the window only for payouts admitted after it. A validator-accepted payout is released at once.],
        [The decision point answers the #term("term-gated-agent-call"). The agent's policy hands `propose_payout` over (`policy.HandOver`): the tool never runs, no approval exists, and the model takes no turn between the handover and the decision. Once the record states the outcome, including after an uncertain effect is settled, a fresh follow-on run starts from the request's prompt followed by the recorded outcome. It does not continue the handed-over run's history: it reads the order, the dispute and the seller's history again, so it tells from the world as it is, not from the reads the handed-over run made. The handed-over run stays the occurrence's explanation (#adr(46)). The follow-on run's policy refuses a second proposal with "the payout is already decided". A reply whose outcome or amount differs from the record, or a follow-on run that ends without an answer, is replaced by a message built from the record, and the agent's text is kept.],
        [The access token names the person; the application's staff table supplies the decision sets that person holds. The identity provider is Hellhound's in-process testing provider. Fabric runs live in `fabric_postgres` because the handed-over run stays readable as the occurrence's explanation while people decide and after, across restarts, and a telling delivered again finds its follow-on run on any node.],
        [Source owners: `apps/payout_desk/src/payout_desk/domain.gleam`, `desks.gleam`, `agent.gleam`, `jobs.gleam`, `workflow.gleam`, `desk_tools.gleam`, `auth.gleam`, `db.gleam`, `provider.gleam`, `review.gleam` and `app.gleam`.],
      )
      #behavior(title: "A correction is paid and told as recorded", area: "Payout desk", level: "boundary")[
        #given[An agent proposes 80.00 and the seller's dispute changed after the model read it.]
        #when[A finance validator opens the card over MCP and corrects the payout to 60.00.]
        #then[The card marks only the dispute as changed, and the release records the balance the release check compared.]
        #then[One payment of 60.00 is made under the release key, and the seller is told it was paid.]
      ]
      #behavior(title: "A handed-over call leaves nothing to expire", area: "Payout desk", level: "boundary")[
        #given[The agent's model says a payout is paid whatever its result says, and its run handed the proposal over.]
        #when[More than a second passes and the run is recovered while the occurrence still waits.]
        #then[The run stays ended as handed over, with no pending approval and two model turns, and nothing is told to the seller.]
        #then[After a correction to 60.00 the follow-on run's model claims 80.00; the seller receives the application's message with the recorded amounts, and the claim is kept, not sent.]
      ]
      #behavior(title: "A job killed between the handover and the filing files once", area: "Payout desk", level: "boundary")[
        #given[The agent job's handler dies after the run handed its proposal over and before the occurrence is filed.]
        #when[Grind delivers the job again.]
        #then[The ended run is read again with its two model turns, one occurrence is filed with no failed attempt, and the payout is paid and told as usual.]
      ]
      #behavior(title: "A handover is filed under the version that produced it", area: "Payout desk", level: "boundary")[
        #given[A run handed its proposal over under recommender version 1, and a later version is deployed before the run's agent job is delivered.]
        #when[The agent job finds the ended run and files its call.]
        #then[The occurrence's recommendation is by version 1, explained by that run.]
      ]
      #behavior(title: "A settlement notice delivered twice tells once", area: "Payout desk", level: "boundary")[
        #given[A payout was paid and told through its follow-on run.]
        #when[The settlement follower runs again and the telling job runs twice at once.]
        #then[The follow-on run takes no further turn, the seller has one reply, and one payment exists.]
      ]
      #behavior(title: "A follow-on run tells from the world as it is", area: "Payout desk", level: "boundary")[
        #given[An agent proposed from a dispute owing 80.00, and the dispute is revised while the occurrence waits.]
        #when[Finance approves and the telling job runs.]
        #then[The follow-on run starts from the request's prompt with the recorded outcome, holds no proposal or read of the handed-over run, and reads the revised dispute; the handed-over run stays ended as handed over.]
      ]
      #behavior(title: "A release the balance does not cover is refused and kept", area: "Payout desk", level: "boundary")[
        #given[The seller's available balance is below the payout.]
        #when[A finance validator approves.]
        #then[The approval is refused, the occurrence keeps waiting with one recorded refusal, and no instruction is written.]
      ]
      #behavior(title: "Redelivery and racing verdicts release one payout", area: "Payout desk", level: "boundary")[
        #given[The request's agent job runs twice at once and the request is submitted again, or two validators approve one payout at once.]
        #when[The desk handles both.]
        #then[One occurrence exists; one approval releases it, the other is refused as already decided, and one instruction is written.]
      ]
      #behavior(title: "A guard that could not tell at the wake-up is retried", area: "Payout desk", level: "boundary")[
        #given[A small payout is held by policy, and its guard loses its database connection once when the hold ends.]
        #when[The wake-up is delivered again.]
        #then[The payout is released and told as paid, with one payment and one instruction.]
        #then[The record holds no refused release and no refused entry.]
      ]
      #behavior(title: "A hold whose wake-up job was lost is swept and released", area: "Payout desk", level: "boundary")[
        #given[A small payout is held by policy, and the Grind job of its wake-up is deleted before the application stops.]
        #when[The application starts again.]
        #then[The start-up sweep admits one wake-up job, and the payout is released, told as paid and paid once.]
      ]
      #behavior(title: "A suspension supersedes pending payouts", area: "Payout desk", level: "boundary")[
        #given[A seller has one payout held by policy and one waiting for finance, or one request whose agent has not run.]
        #when[The seller's account is suspended.]
        #then[The held and the waiting payout lapse as superseded, nothing is paid, and the seller is told each was superseded.]
        #then[The expected request is superseded before it began, and its agent job drives no run.]
      ]
      #behavior(title: "A suspension while the agent works leaves nothing to cancel", area: "Payout desk", level: "boundary")[
        #given[A request's run has handed its proposal over, and the occurrence is not filed yet.]
        #when[The seller is suspended, and then the proposal is admitted.]
        #then[The proposal finds the record superseded before it began and is not filed, the run stays ended as handed over with no follow-on run, nothing is paid, and the seller is told once.]
      ]
      #behavior(title: "A failed agent run and its payout are one record", area: "Payout desk", level: "boundary")[
        #given[The model's provider refuses the first call of a request's agent run.]
        #when[The agent job is delivered again.]
        #then[The occurrence's key is the request's, it holds the failed attempt, and its recommendation comes from a fresh run.]
      ]
      #behavior(title: "A read at two contents is kept as a failed attempt", area: "Payout desk", level: "boundary")[
        #given[A run whose dispute read is not declared a read read an order's dispute twice while it changed, and handed its proposal over.]
        #when[The agent job is delivered twice at once, and then once more.]
        #then[The two deliveries settle the try as failed and are delivered again, and the request's record holds one failed attempt whose cause is `Contradicted` for that read, listed by the review.]
        #then[The next delivery starts the request's second run with the deployed agent and files its payout, with the failed attempt on the occurrence.]
      ]
      #behavior(title: "A repeated read is answered from the first", area: "Payout desk", level: "boundary")[
        #given[The agent's model reads an order's dispute twice, and the dispute changes between the two reads.]
        #when[The run hands its proposal over.]
        #then[The second call took the first call's result, the call is filed with no failed attempt, and the record holds the dispute as it was first read.]
      ]
      #behavior(title: "A call that is not a payout is kept as a failed attempt", area: "Payout desk", level: "boundary")[
        #given[A run handed over a call whose arguments are not a proposal.]
        #when[The agent job settles its try as failed, and is delivered again.]
        #then[The record holds one failed attempt whose cause is `Undecodable` with the reads the model received, their content kept as evidence, and the request's second run files the payout on its second try, with no Grind attempt spent on the first.]
      ]
      #behavior(title: "A proposal for another order or seller is never filed", area: "Payout desk", level: "boundary")[
        #given[A request about an order whose dispute the seller won, owing 40.00, and a run of the earlier recommender version that handed over a call naming another order, or another seller.]
        #when[The agent job finds the call cannot be filed, keeps it as a failed try, and is delivered again.]
        #then[The record holds one failed attempt whose cause is `Undecodable`, the request's second run files a payout for the request's order and seller, and it proceeds and is paid once, from the request's seller, with one instruction for the request's order.]
      ]
      #behavior(title: "The deployed proposal refuses a named seller and order", area: "Payout desk", level: "boundary")[
        #given[The deployed agent's model names another order and seller in its proposal, and the request's deadline passes before its tries are spent.]
        #when[The agent job drives the request's run.]
        #then[Fabric refuses the call's arguments, no call is handed over and nothing is filed, each run that answers instead is a failed attempt, and the request lapses at its deadline with nothing paid.]
      ]
      #behavior(title: "An earlier version's payout is released only for its request", area: "Payout desk", level: "boundary")[
        #given[Two payouts the earlier recommender version filed, one for its request's order and one for another order.]
        #when[Finance opens both cards, both are exported, and finance approves both.]
        #then[Both cards show the payout as proposed and both export; the first is paid, and the release of the second is refused as not for its request, with no instruction written.]
      ]
      #behavior(title: "An earlier version's payout to another seller is not released", area: "Payout desk", level: "boundary")[
        #given[A payout the earlier recommender version filed for its request's order, to another seller than its request's.]
        #when[A finance validator approves the payout to the other seller.]
        #then[The approval is refused as not for its request, the occurrence keeps waiting, no instruction is written, and neither seller's balance changes.]
      ]
      #behavior(title: "Finance is shown a payout that is not for its request", area: "Payout desk", level: "boundary")[
        #given[Two payouts wait for finance, one for its request and one for another order than its request's.]
        #when[A finance validator lists the payouts to decide, opens both cards, and rejects the second.]
        #then[The second's listing and card say why it is not for its request and that its release would be refused, the first carries no such mark, and the seller is told the payout was rejected with finance's reason.]
      ]
      #behavior(title: "A proposal of zero or less is never filed", area: "Payout desk", level: "boundary")[
        #given[A request about an order whose dispute the seller won, and a model that proposes an amount of zero, or of less than zero, and the request's deadline passes before its tries are spent.]
        #when[The agent job drives the request's run and the model proposes.]
        #then[Fabric refuses the call's arguments, nothing is handed over, filed, reserved or paid, the seller's balance is unchanged, and the request lapses at its deadline.]
      ]
      #behavior(title: "A correction to zero or less is refused", area: "Payout desk", level: "boundary")[
        #given[A payout waits for finance.]
        #when[A finance validator corrects it to zero, and to less than zero.]
        #then[Each correction is refused with the reason, no verdict is recorded, and the payout that stands is unchanged.]
      ]
      #behavior(title: "A stored amount of zero or less stops start-up", area: "Payout desk", level: "boundary")[
        #given[A payout, an instruction, a reservation and a posting stored with an amount of zero or less, as the application once accepted them.]
        #when[The application starts, and starts again after an operator repairs them.]
        #then[The first start is refused, naming each of them, and the second starts and reads the repaired payout.]
      ]
      #behavior(title: "A small payout above what is owed asks finance", area: "Payout desk", level: "boundary")[
        #given[A dispute the seller won owes 10.00, and the model proposes 49.99.]
        #when[The agent job files the call for 49.99.]
        #then[The recommendation reports that the amount exceeds what is owed, the payout waits for finance, and no instruction is written.]
      ]
      #behavior(title: "A small payout within what is owed still proceeds", area: "Payout desk", level: "boundary")[
        #given[A dispute the seller won owes 40.00, and the model proposes 40.00, or 30.00.]
        #when[The agent job files the call within what is owed.]
        #then[The recommendation reports that the amount does not exceed what is owed, and the payout is held by policy and then paid.]
      ]
      #behavior(title: "A request for another seller's order is refused", area: "Payout desk", level: "boundary")[
        #given[An order one seller sold, whose dispute that seller won.]
        #when[A request names another seller and that order, and then the order's own seller asks about it.]
        #then[The first request is refused as not that seller's order, with nothing recorded, expected or admitted for it, and the second is taken.]
      ]
      #behavior(title: "A paid order is not requested again", area: "Payout desk", level: "boundary")[
        #given[A dispute the seller won owes 40.00, and the seller's request for that order was paid 40.00.]
        #when[Another request for the same order is submitted.]
        #then[It is refused as an order already requested, with nothing recorded, expected or admitted for it, and the seller's balance is unchanged.]
      ]
      #behavior(title: "Requests for one order sent at once take one", area: "Payout desk", level: "boundary")[
        #given[An order with no request.]
        #when[Eight requests for that order are submitted at once.]
        #then[Exactly one is taken, and each other is refused as an order already requested.]
      ]
      #behavior(title: "A rejected request frees its order", area: "Payout desk", level: "boundary")[
        #given[A request for an order waits for finance, and another request for the order has been refused.]
        #when[Finance rejects the payout and the seller is told, and the seller requests the order again.]
        #then[The new request is taken.]
      ]
      #behavior(title: "A request id is taken by one request", area: "Payout desk", level: "boundary")[
        #given[A request was taken.]
        #when[It is sent again as it was, and then sent with the same id for another order, and for another seller.]
        #then[The resend is taken and changes nothing, its deadline included, also from a node with a shorter expected time; the other two are refused as another request under a taken id, and the request first taken stands.]
      ]
      #behavior(title: "A request for an unknown order is refused", area: "Payout desk", level: "boundary")[
        #given[No order has the id a request names.]
        #when[The request is submitted.]
        #then[It is refused as an unknown order, with nothing recorded, expected or admitted for it.]
      ]
      #behavior(title: "Another seller's won dispute gives a request no signal", area: "Payout desk", level: "boundary")[
        #given[A stored request names one seller and an order another seller sold, whose dispute that seller won.]
        #when[The request's agent proposes what that dispute owes and the call is filed.]
        #then[The recommendation does not report that the seller won, the payout waits for finance, and no instruction is written.]
      ]
      #behavior(title: "A run that answers without proposing is a failed attempt", area: "Payout desk", level: "boundary")[
        #given[A model whose proposal is refused answers the seller without proposing, and the request's deadline passes before its tries are spent.]
        #when[The agent job drives the request's run, and is delivered again after each failed try.]
        #then[The record holds a failed attempt with the answer's text for each such run, a fresh run follows each, the review lists the request with its attempts, and the request lapses at its deadline.]
      ]
      #behavior(title: "Racing deliveries record a failed run once", area: "Payout desk", level: "boundary")[
        #given[A request's first run has answered without proposing.]
        #when[Four deliveries of its agent job each take the first try and then settle its failure at once.]
        #then[Each is delivered again for the second try, and the record holds one failed attempt.]
      ]
      #behavior(title: "A run whose reads are envelopes is retried in a fresh run", area: "Payout desk", level: "boundary")[
        #given[A run handed its proposal over while its read tools returned an envelope around each value, and was not filed.]
        #when[The agent job finds it, settles its try as failed, and is delivered again.]
        #then[The record holds one failed attempt whose cause is `ReadFailed` for the first read, with the reads as the run recorded them, and the request's second run files a payout whose reads are the tools' values and whose signals come from them.]
      ]
      #behavior(title: "Evidence that cannot be kept keeps the agent job", area: "Payout desk", level: "boundary")[
        #given[The evidence table refuses every insert.]
        #when[A run hands its proposal over, and the table then takes inserts again.]
        #then[Nothing is filed and no attempt is recorded while the table refuses, the job tries again without spending one of the request's tries, and it then files the payout from the same run.]
      ]
      #behavior(title: "Evidence that cannot be read back keeps the agent job", area: "Payout desk", level: "boundary")[
        #given[The evidence table keeps each row where its reference does not find it.]
        #when[A run hands its proposal over, and the table then keeps rows under their references again.]
        #then[While the fault lasts the filing transaction rolls back with the evidence it kept, so no payout, no failed attempt and no evidence is recorded, and the job tries again without spending one of the request's tries; it then files the payout from the same run.]
      ]
      #behavior(title: "A request whose tries are spent is given up", area: "Payout desk", level: "boundary")[
        #given[Every run of a request's agent fails, and the request allows three tries, spent well before its deadline.]
        #when[The third run fails.]
        #then[The record ends given up with the third failure, its three failed attempts and no occurrence, and the seller is told once, without waiting for the deadline, that no payout could be proposed and nothing was paid.]
        #then[The agent job completes on its first counted attempt, the review lists the request as given up with its attempts, and the coverage counts one record given up before a recommendation.]
      ]
      #behavior(title: "A request whose agent job ends for good is abandoned", area: "Payout desk", level: "boundary")[
        #given[A request's agent job is on its last counted attempt, with tries left, its model fails, and the store refuses to record the failure.]
        #when[The job is delivered.]
        #then[The delivery abandons the request's key with why the job ended, and the job fails for good.]
        #then[The record ends abandoned with no failed attempt and no occurrence, and the seller is told at once, without waiting for the deadline, that no payout could be proposed.]
      ]
      #behavior(title: "A discarded agent job abandons its key", area: "Payout desk", level: "boundary")[
        #given[A request's payout is expected and its request row is not there.]
        #when[The agent job is delivered.]
        #then[The job is discarded and the record ends abandoned with why.]
      ]
      #behavior(title: "A deadline that passes between tries completes the job", area: "Payout desk", level: "boundary")[
        #given[Every run of a request's agent fails, and the request's payout is expected for a second and a half, before its tries are spent.]
        #when[The deadline passes between two deliveries of the agent job.]
        #then[The record lapses with its failed attempts and the seller is told once that nothing was paid; the job's next delivery finds the record ended and completes without a run, and the review lists the request as lapsed with its attempts and the last cause.]
      ]
      #behavior(title: "Reads about another order give the request no signal", area: "Payout desk", level: "boundary")[
        #given[The agent's model reads the request's order, another order's dispute that the seller won, and another seller's history.]
        #when[The agent job files the call its run handed over.]
        #then[The recommendation reports no signal, the policy asks finance, and the reads on the record are the ones the model made.]
      ]
      #behavior(title: "A record from before reads beside a new one", area: "Payout desk", level: "boundary")[
        #given[One payout's record names its reads by a bare id, and another's by the question as canonical JSON.]
        #when[Both are decided, exported and replayed under a stricter candidate, and each dispute is revised.]
        #then[Both export with every read resolved, the candidate answers both from what each record holds, and a card flags the revised dispute on both.]
      ]
      #behavior(title: "A request named like another's retry has its own run", area: "Payout desk", level: "boundary")[
        #given[Request `c`'s first agent run fails and is retried, and then request `c-1` arrives.]
        #when[Both agents propose.]
        #then[Each occurrence is explained by its own request's run and holds its own order and amount.]
      ]
      #behavior(title: "A follow-on model that proposes again is denied", area: "Payout desk", level: "boundary")[
        #given[A payout was approved, and the follow-on run's model proposes it again.]
        #when[The policy answers the repeated call.]
        #then[The call is denied as already decided, the follow-on run completes without a second handover, and the seller is told from the record with the agent's reply kept.]
      ]
      #behavior(title: "A new undo window applies only to new payouts", area: "Payout desk", level: "boundary")[
        #given[Version 1 holds a small payout for 2 seconds.]
        #when[Version 2 with a 10-second window is published and another small payout arrives.]
        #then[The new payout is held for 10 seconds, and the earlier one keeps its 2 seconds and is paid.]
      ]
      #behavior(title: "A provider timeout is settled by a lookup", area: "Payout desk", level: "boundary")[
        #given[The payment provider pays and answers after the client's deadline.]
        #when[The payment is reconciled.]
        #then[The reported effects are uncertain and then performed, with one payment request, one payment and one lookup.]
      ]
      #behavior(title: "A worker killed after the provider answered pays once", area: "Payout desk", level: "boundary")[
        #given[The payment worker is killed after the provider answered.]
        #when[The payment runs again.]
        #then[One payment exists, at least one lookup ran, and the reported effect is performed.]
      ]
      #behavior(title: "A hold may be withdrawn only while it lasts", area: "Payout desk", level: "boundary")[
        #given[A small payout is held by policy.]
        #when[A validator who is neither its decider nor a withdrawer withdraws it, a withdrawer withdraws it during the hold, or a withdrawer withdraws another after its hold ended.]
        #then[The first is refused; the second settles the occurrence as withdrawn and the seller is told so; the third is refused as not held and that payout is paid.]
      ]
      #behavior(title: "An escalation lets the head of finance decide", area: "Payout desk", level: "boundary")[
        #given[A payout of 800.00 has one approval from finance, the head of finance is refused as not eligible, and the application restarts with the store clock 61 minutes later.]
        #when[The wake-ups due on the store clock are delivered through the wake-up worker's code path.]
        #then[The head of finance becomes eligible, and the card shows each alternative's count: one of two approvals from finance, none of one from the head of finance.]
        #then[The head of finance approves alone, and the payout is released and told as paid.]
      ]
      #adr(33) #adr(38) #adr(35) #adr(37) #adr(39) #adr(48) #adr(53)
    ]
    #subsection(title: "Moderation desk")[
      #answers(title: "Moderation at volume without a database",
        responsibility: [Moderate posts at the `moderation` decision point in one VM: a cascade of models recommends, versioned policies proceed or ask people at a live desk, and the follower applies the platform consequence.],
        interface: [`app.start`, `app.stop` and `app.receive`; `intake.receive`, which answers admitted or duplicate and refuses a post whose id makes no key, `intake.edit` and `intake.appeal`; one desk process per person on duty; `gate.publish_if_clear`, which answers published or held. Native `Post` and `Action` types; `Action` is the point's output: publish, hide for a violation, or escalate.],
        interactions: [The `decisions` core owns the record, the verbs, policy evaluation, cards, examples, sequential replay and the invariant check. `decisions_otp` owns the in-memory store, the runtime's sweeper, dispatcher and eight workers, the isolated model call of each cascade stage, parallel replay and hints. Sinal carries the application's events and the runtime's events to the operator's counter.],
        invariants: [A post revision is admitted once by its key, in the transaction that records that a recommendation is expected for it within 120 minutes and three tries and submits its trigger (`runtime.submit`). A worker's delivery is one `decisions.work`: the record gives the key's open try, the cascade runs on it as an isolated model try (`isolated.try`), and the try is settled; a key already recommended or ended runs no model. A payload that names no revision in the store abandons the key (`Abandon`). The gated tool records only the action under the release key; its guard refuses a post that no longer exists. The follower applies visibility, a strike, a safety case and one notification in the transaction that delivers the settlement notice, and changes nothing for a revision an edit replaced. An edit supersedes every occurrence about the post that is expected, waiting or held; a worker still classifying the replaced revision then finds its key ended when it settles its try, and writes nothing. A late recommendation that begins expired after its expectation was given up, abandoned or lapsed settles as superseded: the follower changes nothing, and the post waits for its next revision. A verdict the gated tool refuses ends the card for every moderator: the transaction that records the refused verdict reports `release_refused` about the post, which supersedes every occurrence about it that released nothing, so the card leaves every queue, and its settlement is that the release was refused. A claim row keeps a second moderator off an open card. A policy version and its classifier version are published together.],
        failure: [A model that hangs is killed at its deadline and one that raises is contained; each failure is a failed try on the record, and the runtime delivers the trigger again after a backoff. The last of the revision's tries gives its expectation up with its failure, so its record settles, the post stays pending until its next revision, and later posts still settle; nothing is set aside. The runtime sets a trigger aside only after a bounded number of crashed or refused deliveries. A refused release is recorded once per card: a desk process whose write of the refusal fails crashes still holding the claim, so the desk supervisor starts it again and the new process opens the card and records the refusal, which ends the card. The follower changes nothing for a post that no longer exists. A stale card is refused and the moderator reopens it; a refusal whose disposition is `Retry` is tried again a bounded number of times; a moderator who missed hints reads the whole queue again. A desk process whose subscriptions cannot be made fails its start, and the desk supervisor starts it again. When the store owner exits, the tree restarts on an empty store and seeds it again.],
      )
      #points(
        [Version 1 lets the rule model's answers proceed and asks moderators about the rest, then seniors after 30 minutes waited. Version 2 also lets a confident publish by an established author proceed, and a confident spam hide proceed after an undo window of 5 minutes during which a senior may withdraw it, each with a 2 per cent sample for reviewers. It asks seniors about self-harm and violence, and it needs two different holders of `moderators` for a hide for abuse. After 30 minutes waited, either version asks one senior; a senior's approval already standing meets that step and releases the output, and a moderator's does not.],
        [The rule model declines when no rule applies and the classifier answers. Each stage is an isolated model call with its own deadline: 100 ms for the rules and 300 ms for the classifier. Replay runs the same cascade over recorded reads.],
        [A #term("term-promotion-gate") replays the recorded examples across schedulers under a candidate classifier and policy, and publishes both only when the candidate's agreement clears 98 per cent over at least 50 proceeding examples. Publication itself checks only publishability; the gate is the application's rule for when to call it.],
        [The root supervisor is rest-for-one over the store owner, the platform seeder, the operator's counter, the desk supervisor and the runtime. A store owner restart loses the whole record; this application makes no durability claim, and `decisions_postgres` is the durable store.],
        [The `gleam run` figures are one run on one machine; no test asserts them.],
        [Source owners: `apps/moderation_desk/src/moderation_desk/app.gleam`, `point.gleam`, `domain.gleam`, `wiring.gleam`, `models.gleam`, `intake.gleam`, `desk.gleam`, `followers.gleam` and `gate.gleam`.],
      )
      #behavior(title: "Killed processes lose no decision", area: "Moderation desk", level: "boundary")[
        #given[3 000 posts move while a worker, the sweeper, the dispatcher or a desk process is killed every 50 ms, some classifiers hang once and two always raise.]
        #when[The healthy posts settle.]
        #then[The library's invariant check passes, every healthy post settled with exactly one notification, and the eight workers are running.]
        #then[The two broken posts are given up, each with exactly three failed attempts, every record is settled, and nothing is set aside.]
      ]
      #behavior(title: "A store owner restart starts an empty store", area: "Moderation desk", level: "boundary")[
        #given[The store owner is killed.]
        #when[The root supervisor restarts the tree.]
        #then[The store and the runtime are new processes, the store holds no occurrence, and a new post is moderated.]
      ]
      #behavior(title: "A post delivered by many is admitted once", area: "Moderation desk", level: "boundary")[
        #given[Twenty processes deliver one post at once.]
        #when[Intake receives them.]
        #then[One is admitted and nineteen are duplicates, with one occurrence and one notification.]
      ]
      #behavior(title: "A raising classifier is given up after three tries", area: "Moderation desk", level: "boundary")[
        #given[The classifier raises on one post every time.]
        #when[The runtime works its trigger.]
        #then[The record holds three raised attempts and has ended given up with the third, nothing is set aside, and the next post still settles.]
      ]
      #behavior(title: "The promotion gate holds a candidate that disagrees", area: "Moderation desk", level: "boundary")[
        #given[400 posts were decided under version 1.]
        #when[A candidate whose answers would let abuse through is replayed, and then a candidate that agrees.]
        #then[The first is held and policy version 1 and classifier 1 stay published; the second publishes version 2 with classifier 2.]
        #then[A replay across processes produces the same tally as the sequential replay.]
      ]
      #behavior(title: "A correction makes an open card stale", area: "Moderation desk", level: "boundary")[
        #given[A moderator holds a card and a senior corrects its output.]
        #when[The moderator approves on the earlier card.]
        #then[The verdict is refused as stale, and the moderator's approval on the reopened card releases the correction.]
      ]
      #behavior(title: "A refusal whose write fails is recorded once after a restart", area: "Moderation desk", level: "boundary")[
        #given[A moderator reads a card, its post is deleted meanwhile, and the first write of a refused verdict fails.]
        #when[The moderator approves.]
        #then[The moderator's process crashes and is started again, the new process records the refusal, and the record holds one refusal by that moderator.]
      ]
      #behavior(title: "A refused verdict takes the card off every queue", area: "Moderation desk", level: "boundary")[
        #given[Two moderators are at the desk; one reads a card and its post is deleted meanwhile.]
        #when[The moderator approves and the gated tool refuses the release.]
        #then[The occurrence expires as superseded by `release_refused`, its settlement is that the release was refused, and the settlement is delivered.]
        #then[The other moderator, on duty afterwards, does not open the card, and the record holds one refusal.]
      ]
      #behavior(title: "An escalation accepts only what the standing approvals meet", area: "Moderation desk", level: "boundary")[
        #given[Under version 2, two hides for abuse each have one approval standing: one from a moderator and one from a senior.]
        #when[The store clock passes 30 minutes waited.]
        #then[The hide a senior approved is released and the post is hidden.]
        #then[The hide a moderator approved goes on waiting, now for seniors, and its post stays pending.]
      ]
      #behavior(title: "An edit before the answer supersedes the expected recommendation", area: "Moderation desk", level: "boundary")[
        #given[The runtime is paused after a post was admitted.]
        #when[The author edits the post and the runtime resumes.]
        #then[The first revision's record is superseded before it began, the backlog is empty, and the coverage counts one record superseded before a recommendation.]
      ]
      #behavior(title: "A held hide can be taken back or superseded", area: "Moderation desk", level: "boundary")[
        #given[Version 2 accepts a confident spam hide and holds it.]
        #when[A moderator and then a senior withdraw it, or the author edits the post during the hold.]
        #then[The moderator is refused; the senior's withdrawal settles it as withdrawn, nothing is released, and the post stays published.]
        #then[After an edit the held hide expires as superseded, and the only release is the new revision's publish.]
      ]
      #behavior(title: "Escalations survive a stopped runtime", area: "Moderation desk", level: "boundary")[
        #given[The runtime is paused while three occurrences wait for moderators.]
        #when[The store clock passes 30 minutes waited and the runtime is started again.]
        #then[Nothing moves while it is paused, and after the restart all three wait for seniors.]
      ]
      #behavior(title: "An upheld appeal changes no verdict", area: "Moderation desk", level: "boundary")[
        #given[A hidden post is appealed and the appeal is upheld.]
        #when[The application records the appeal.]
        #then[The record gains an assessment that the output was wrong; its status and verdicts are unchanged, the post is published and the strike is removed.]
      ]
      #adr(33) #adr(38) #adr(36) #adr(37) #adr(44) #adr(53)
    ]
  ])
]
