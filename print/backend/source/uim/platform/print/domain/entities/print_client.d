/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A print client: the agent next to the printers (SAP Print Client style)
/// that polls the service for the tasks of its printers, prints them and
/// reports the result. It authenticates with a client token
/// ("<clientId>.<secret>"); only the SHA-256 hash of the secret is stored.
module uim.platform.print.domain.entities.print_client;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct PrintClient {
  mixin TenantEntity!PrintClientId;

  string name;
  string description;
  PrintClientStatus status = PrintClientStatus.registered;
  string clientVersion;
  string hostName;
  string ipAddress;
  string osType;
  string osVersion;
  long lastSeenAt; /// last heartbeat or fetch (std time)
  string tokenHash; /// "sha256:<hex>" of the token secret (never exposed)
  long tokenIssuedAt;

  bool hasToken() const {
    return tokenHash.length > 0;
  }

  /// Silent for longer than timeoutSeconds (and once seen).
  bool isSilentAt(long now, long timeoutSeconds) const {
    return lastSeenAt > 0 && plusSeconds(lastSeenAt, timeoutSeconds) < now;
  }

  void validate() const {
    requireId(id.value, "clientId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireMaxLength(clientVersion, 50, "clientVersion");
    requireOptionalHost(hostName, "hostName");
    requireOptionalHost(ipAddress, "ipAddress");
    requireMaxLength(osType, 50, "osType");
    requireMaxLength(osVersion, 50, "osVersion");
  }
}

///
unittest {
  PrintClient c;
  c.id = PrintClientId("agent-1");
  assert(failsWith(PrtErrorKind.invalid, () { c.validate(); }));
  c.name = "Agent 1";
  c.hostName = "ws-0815";
  c.validate();
  assert(!c.hasToken && !c.isSilentAt(100, 60));
  c.lastSeenAt = 1;
  assert(c.isSilentAt(plusSeconds(1, 61), 60) && !c.isSilentAt(plusSeconds(1, 59), 60));
}
