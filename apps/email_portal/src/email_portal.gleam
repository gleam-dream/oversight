//// Application-owned account policy, pending evidence, and sequential session
//// publication. Callers own the Correio service, capture, and runtime lifecycle.

import correio/address
import correio/capture
import correio/challenge
import correio/delivery
import correio/message
import correio/passwordless
import correio/passwordless/memory
import correio/passwordless/store
import correio/testing
import correio_mailbox
import envoy
import gleam/bit_array
import gleam/crypto
import gleam/dict.{type Dict}
import gleam/erlang/process
import gleam/http/request
import gleam/io
import gleam/list
import gleam/otp/static_supervisor
import gleam/result
import gleam/string
import gleam/time/timestamp

pub type AccountId {
  AccountId(Int)
}

pub type Account {
  Account(id: AccountId, email: address.Address, enabled: Bool)
}

pub type Authentication {
  EmailVerification
}

pub type Principal {
  Principal(account: AccountId, authentication: Authentication)
}

pub opaque type Session {
  Session(id: String, principal: Principal)
}

pub opaque type Portal {
  Portal(
    service: passwordless.Service(AccountId),
    from: address.Address,
    sender: delivery.Sender,
    sessions: Dict(String, Session),
  )
}

pub opaque type Pending {
  Pending(id: String, account: AccountId, destination: String, phase: Phase)
}

type Phase {
  AwaitingAnswer
  Recovering(passwordless.VerifyRecovery(AccountId))
  Confirmed(challenge.Verified(AccountId))
}

pub type RequestError {
  AccountDeniedForRequest
  IssuanceFailed(passwordless.IssueError(AccountId))
  InvalidMail(message.MessageError)
}

pub type ConfirmationError {
  AccountDenied
  VerificationFailed(passwordless.VerifyError(AccountId))
  PublicationFailed
}

pub type Confirmation {
  Retry(pending: Pending, reason: ConfirmationError)
  SignedIn(Session)
}

/// Names the environment variable that holds the challenge key: 32 bytes,
/// hex or base64 encoded. Instances that share a challenge store must share
/// this key, or none of them can verify the others' challenges.
pub const challenge_key_variable = "EMAIL_PORTAL_CHALLENGE_KEY"

/// The HMAC key Correio uses to derive stored verifiers. A store reader who
/// also knows the key can test every short code offline, so it is secret,
/// random and never a literal in source. Build one with `challenge_key`.
pub opaque type ChallengeKey {
  ChallengeKey(bytes: BitArray, source: KeySource)
}

pub type KeySource {
  /// Read from `challenge_key_variable`.
  Configured
  /// Generated at boot: challenges issued before a restart do not verify.
  Generated
}

pub type KeyError {
  KeyNotEncoded
  KeyWrongLength(bytes: Int)
  KeyAllZero
}

const key_bytes = 32

/// The configured key, or 32 fresh random bytes when none is configured.
/// Pass `envoy.get(challenge_key_variable)`. A configured value must decode
/// to exactly 32 bytes and is refused when every byte is zero.
pub fn challenge_key(
  configured: Result(String, Nil),
) -> Result(ChallengeKey, KeyError) {
  case configured {
    Ok(text) -> {
      use bytes <- result.try(decode_key(string.trim(text)))
      use bytes <- result.try(check_key(bytes))
      Ok(ChallengeKey(bytes, Configured))
    }
    Error(Nil) -> {
      use bytes <- result.try(check_key(crypto.strong_random_bytes(key_bytes)))
      Ok(ChallengeKey(bytes, Generated))
    }
  }
}

/// Hex first: a 64-character hex key is also valid base64 of another length,
/// while padded base64 of 32 bytes is never valid hex.
fn decode_key(text: String) -> Result(BitArray, KeyError) {
  bit_array.base16_decode(text)
  |> result.lazy_or(fn() { bit_array.base64_decode(text) })
  |> result.replace_error(KeyNotEncoded)
}

fn check_key(bytes: BitArray) -> Result(BitArray, KeyError) {
  case bit_array.byte_size(bytes) {
    size if size != key_bytes -> Error(KeyWrongLength(size))
    _ ->
      case bytes == <<0:size(key_bytes)-unit(8)>> {
        True -> Error(KeyAllZero)
        False -> Ok(bytes)
      }
  }
}

pub fn key_source(key: ChallengeKey) -> KeySource {
  key.source
}

/// The challenge rules for this portal's sign-ins, bound to its scope and
/// purpose. Adjust the policy with `challenge.with_policy` before building the
/// service.
pub fn challenge_config(
  key: ChallengeKey,
) -> Result(challenge.Config, challenge.ConfigError) {
  challenge.new("portal", "login", key.bytes)
}

/// The passwordless service for this portal's sign-in challenges.
pub fn service(
  store: store.Store(AccountId),
  config: challenge.Config,
) -> passwordless.Service(AccountId) {
  passwordless.new(store, config)
}

/// The caller threads this state sequentially. A real application supplies a
/// durable, atomic publisher keyed by session_id; this local recipe is ephemeral.
pub fn new(
  service: passwordless.Service(AccountId),
  from: address.Address,
  sender: delivery.Sender,
) -> Portal {
  Portal(service, from, sender, dict.new())
}

/// Delivery outcomes remain explicit. In particular, OutcomeUnknown is returned
/// unchanged and never retried. Pending metadata itself grants no session.
pub fn request(
  portal: Portal,
  account: Account,
  method: passwordless.Method,
) -> Result(#(Pending, delivery.Outcome), RequestError) {
  use _ <- result.try(case account.enabled {
    True -> Ok(Nil)
    False -> Error(AccountDeniedForRequest)
  })
  let destination = address.email(account.email)
  use issued <- result.try(
    passwordless.issue(portal.service, account.id, destination, method)
    |> result.map_error(IssuanceFailed),
  )
  let id = challenge.id(issued.challenge)
  let answer = issued.answer
  let body = case method {
    passwordless.MagicLink ->
      "Confirm sign-in:\nhttps://portal.example/confirm/" <> id <> "/" <> answer
    passwordless.EmailCode(_) -> "Verification code: " <> answer
  }
  // The mail is named and dated after its challenge, so a mail sent again for
  // the same challenge is the same message.
  use message_id <- result.try(message.id(id) |> result.map_error(InvalidMail))
  let at =
    timestamp.from_unix_seconds_and_nanoseconds(0, issued.issued_at * 1_000_000)
  use mail <- result.try(
    message.new(
      from: portal.from,
      to: account.email,
      subject: "Confirm sign-in",
      body: message.Text(body),
      id: message_id,
      at:,
    )
    |> result.map_error(InvalidMail),
  )
  Ok(#(
    Pending(id, account.id, destination, AwaitingAnswer),
    portal.sender(mail),
  ))
}

/// The account comes from the application's current trusted lookup. The
/// publisher must treat session_id as an idempotency key even when its reply is
/// lost. Keep returned Retry evidence in application custody, never in a cookie.
pub fn confirm(
  portal: Portal,
  pending: Pending,
  answer: String,
  current_account: Account,
  publish: fn(Session) -> Result(Nil, Nil),
) -> #(Portal, Confirmation) {
  case
    current_account.enabled
    && current_account.id == pending.account
    && address.email(current_account.email) == pending.destination
  {
    False -> #(portal, Retry(pending, AccountDenied))
    True -> {
      let evidence = case pending.phase {
        AwaitingAnswer ->
          passwordless.verify(
            portal.service,
            pending.id,
            pending.destination,
            answer,
          )
        Recovering(recovery) -> passwordless.recover_verify(recovery)
        Confirmed(evidence) -> Ok(evidence)
      }
      case evidence {
        Error(passwordless.VerifyUnknown(recovery) as error) -> #(
          portal,
          Retry(
            Pending(..pending, phase: Recovering(recovery)),
            VerificationFailed(error),
          ),
        )
        Error(passwordless.VerifyFailed(_) as error) -> #(
          portal,
          Retry(pending, VerificationFailed(error)),
        )
        Error(passwordless.Refused(_) as error) -> #(
          portal,
          Retry(
            Pending(..pending, phase: AwaitingAnswer),
            VerificationFailed(error),
          ),
        )
        Ok(evidence) ->
          publish_session(
            portal,
            Pending(..pending, phase: Confirmed(evidence)),
            evidence,
            publish,
          )
      }
    }
  }
}

fn publish_session(
  portal: Portal,
  pending: Pending,
  evidence: challenge.Verified(AccountId),
  publish: fn(Session) -> Result(Nil, Nil),
) -> #(Portal, Confirmation) {
  let id = challenge.verification_id(evidence)
  // This is a native application principal, not a Hellhound OIDC identity.
  let session =
    Session(id, Principal(challenge.subject(evidence), EmailVerification))
  case dict.get(portal.sessions, id) {
    Ok(existing) -> #(portal, SignedIn(existing))
    Error(Nil) ->
      case publish(session) {
        Error(Nil) -> #(portal, Retry(pending, PublicationFailed))
        Ok(Nil) -> #(
          Portal(..portal, sessions: dict.insert(portal.sessions, id, session)),
          SignedIn(session),
        )
      }
  }
}

pub fn pending_id(pending: Pending) -> String {
  pending.id
}

/// Public publication identity, not a browser bearer credential.
pub fn session_id(session: Session) -> String {
  session.id
}

pub fn principal(session: Session) -> Principal {
  session.principal
}

pub fn session_count(portal: Portal) -> Int {
  dict.size(portal.sessions)
}

/// Local executable evidence. The domain is a test fixture. No key, answers,
/// messages, evidence, account data, or session IDs are printed.
pub fn main() {
  let assert Ok(key) = challenge_key(envoy.get(challenge_key_variable))
  case key_source(key) {
    Configured -> Nil
    Generated ->
      io.println_error(
        challenge_key_variable
        <> " is unset: using a random challenge key generated at boot. "
        <> "Challenges issued before a restart, or by another instance, will not verify.",
      )
  }
  // The challenge store runs only as a child of the application's supervisor.
  let challenges = process.new_name("email_portal_challenges")
  let assert Ok(store_config) = memory.new(challenges, 10)
  let assert Ok(_) =
    static_supervisor.new(static_supervisor.OneForOne)
    |> static_supervisor.add(memory.supervised(store_config))
    |> static_supervisor.start
  let assert Ok(capture) = capture.start(10)
  let assert Ok(config) = challenge_config(key)
  let service = service(memory.store(challenges), config)
  let assert Ok(from) = address.parse("login@example.com")
  let assert Ok(email) = address.parse("alice@example.com")
  let account = Account(AccountId(42), email, True)
  let portal = new(service, from, capture.sender(capture))
  let assert Ok(checkpoint) = capture.checkpoint(capture)
  let assert Ok(#(pending, delivery.Accepted(_))) =
    request(portal, account, passwordless.MagicLink)
  let assert Ok(mail) = testing.await(checkpoint, testing.to(email), 0)
  let assert Ok(mailbox) = correio_mailbox.new(capture, at: "/dev/mail")
  let assert Ok(inspect) = request.to("http://localhost/dev/mail/1")
  let assert 200 = correio_mailbox.handle(mailbox, inspect).status
  let assert 0 = session_count(portal)
  let assert message.Text(body) = message.view(mail).body
  let assert Ok(answer) = list.last(string.split(body, "/"))
  let #(portal, confirmation) =
    confirm(portal, pending, answer, account, fn(_) { Error(Nil) })
  let assert Retry(confirmed, PublicationFailed) = confirmation
  let #(portal, confirmation) =
    confirm(portal, confirmed, "", account, fn(_) { Ok(Nil) })
  let assert SignedIn(session) = confirmation
  let assert Principal(AccountId(42), EmailVerification) = principal(session)
  let assert 1 = session_count(portal)
  let assert Ok(Nil) = capture.stop(capture)
  io.println(
    "Email portal: delivery, mailbox inspection, intentional verification, and session recovery passed.",
  )
}
