/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Print clients (Manage). A client authenticates with a token issued here
/// ("<clientId>.<secret>", shown once); issuing a new one revokes the old.
/// A client that still drives printers cannot be deleted.
module uim.platform.print.application.usecases.clients;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ManageClientsUseCase : ResourceInteractor!(PrintClient, PrintClientId, ClientInput), IManageClients {
  protected IClientTokenService tokens;

  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy,
    IClientTokenService tokens) {
    super(repos, clock, audit, unitOfWork, policy);
    this.tokens = tokens;
  }

  protected override IPrtRepository!(PrintClient, PrintClientId) store() {
    return repos.clients;
  }

  protected override string term() {
    return "client";
  }

  protected override string eventPrefix() {
    return "client";
  }

  protected override ClientInput toInput(const PrintClient e) {
    return ClientInput(e.name, e.description, e.clientVersion, e.hostName, e.ipAddress, e.osType, e.osVersion);
  }

  protected override void fromInput(TenantId t, ref PrintClient e, ClientInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.clientVersion = i.clientVersion.strip;
    e.hostName = i.hostName.strip;
    e.ipAddress = i.ipAddress.strip;
    e.osType = i.osType.strip;
    e.osVersion = i.osVersion.strip;
  }

  protected override void authorizeWrite(TenantId t, const PrintClient e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override Json beforeRemove(TenantId t, const PrintClient e, const Caller caller) {
    auto printers = repos.printers.countByReference(t, "clientId", e.id.value);
    if (printers > 0)
      throw PrtException.ruleViolation("rule.clientInUse", e.id.value, printers.to!string);
    return Json.emptyObject;
  }

  ClientTokenResult issueToken(TenantId t, PrintClientId id, const Caller caller) {
    caller.require(manageScope);
    auto c = get(t, id, caller);
    auto secret = tokens.newSecret();
    auto renewed = c.hasToken;
    c.tokenHash = tokens.hash(secret);
    c.tokenIssuedAt = now;
    stampUpdated(c, caller.user, now);
    repos.clients.save(c);
    emit("clientToken.issued", t, caller.user, id.value, Json(["renewed": Json(renewed)]));
    return ClientTokenResult(id.value, id.value ~ "." ~ secret);
  }
}
