# Bind application listeners before routing them

<a id="adr-0047"></a>

Recorded on 2026-11-29. Supersedes the bounded retry and the same-address
rebinding of
[ADR 0018](0018-isolate-sso-listener-startup-and-shutdown.md#adr-0018); the
owner actor, its exit trapping and its shutdown stand.

## Decision

- An application listener binds port 0 and keeps the port the operating
  system assigned until the application stops. No application asks for a
  free port, releases it and binds it later.
- When what a listener serves needs the listener's address first (an OpenID
  `redirect_uri`, a token audience), the listener binds before that handler
  exists and answers 503 until the application installs it. The SSO portal's
  server owner holds the handler (`server.serve`); the Protected MCP service,
  the payout desk and the clinic registration desk use a small holder
  process (`routed`).
- A Hellhound restart in the SSO portal installs a new handler on the same
  listener, so the portal's address is never released while the portal
  runs. The portal no longer restarts its web tier alone.

## Rationale and alternatives

- Validation on 29 November 2026 failed the SSO portal's tests in two
  consecutive CI runs with `Eaddrinuse`, followed by a request that failed
  with "peer closed". The portal took a port from a probe socket that it
  then closed, configured Hellhound with that address, and only later bound
  it; a restart released the port and bound it again. In both windows
  another socket of the same node can take the port: an outgoing connection
  takes it as its local port, and a client reconnecting to the released
  address can connect to itself. The retry narrowed that window and could
  not close it.
- Holding a probe socket open while Mist binds the same port depends on
  platform `SO_REUSEADDR` semantics. Mist and Glisten take no listen socket
  or descriptor from the caller, so the application cannot hand over a
  socket it already owns. A forwarding proxy in front of the web tier would
  keep a real web-tier restart at a stable address, at the cost of an
  extra process and connection hop that the example does not otherwise need.
- Moving the portal to a new address on every web-tier restart would leave
  Hellhound's `redirect_uri` naming a released port.

## Consequences

- Each affected listener resolves its handler through one process call per
  request.
- The SSO session-restart test covers a Hellhound restart; a separate test
  shows the restart keeps the listener and its address. The release test
  checks that no socket of the node still holds the released port instead
  of binding it again.
- `access.SignIn.relying_party` in the clinic registration desk takes the
  redirect URI, built from the port its listener bound.
