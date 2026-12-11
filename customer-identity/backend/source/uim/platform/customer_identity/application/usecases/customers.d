/// Customer data (read: Read):
///
///   customers   maintained by customer care (Manage): unique e-mail
///               address, minimum age of the site policy, quota of the
///               plan; lock / unlock, verify, password reset and session
///               revocation (Support); export (Manage); deleting erases the
///               customer with sessions, identities, consents and activity
///   sessions    revoke (Support)
///   identities  link / unlink social and federated identities (Manage):
///               one customer per external id and provider, the last way
///               to log in cannot be unlinked
///   consents    grant (the current version) / withdraw on behalf of the
///               customer (Support; sites: Authenticate)
///   activity    the customer events, newest first
module uim.platform.customer_identity.application.usecases.customers;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Format marker of the customer data export.
enum string exportFormat = "uim.customeridentity.export/1";

/// Create a one-time code (verification or password reset), keep its hash
/// on the customer and send it. The caller saves the customer.
CodeResult issueCode(TenantId t, ref Customer c, string kind, long now, long hours, ISecretGenerator secrets,
  ICustomerMessenger messenger, bool reveal) {
  auto code = secrets.generate();
  auto expires = plusSeconds(now, hours * 3600);
  if (kind == "verification") {
    c.verificationHash = tokenDigest(code);
    c.verificationExpiresAt = expires;
  } else {
    c.resetHash = tokenDigest(code);
    c.resetExpiresAt = expires;
  }
  messenger.send(CustomerMessage(t, c.id.value, c.email, c.locale, kind, code, expires));
  return CodeResult(c.id.value, true, reveal ? code : "", expires);
}

/// Remove the sessions, identities, consents and activity of a customer;
/// returns the counts (audit data).
Json eraseCustomerData(CidRepositories repos, TenantId t, CustomerId id) {
  auto j = Json.emptyObject;
  j["sessions"] = repos.sessions.removeByReference(t, "customerId", id.value);
  j["identities"] = repos.identities.removeByReference(t, "customerId", id.value);
  j["consents"] = repos.consents.removeByReference(t, "customerId", id.value);
  j["events"] = repos.events.removeByReference(t, "customerId", id.value);
  return j;
}

class ManageCustomersUseCase : ResourceInteractor!(Customer, CustomerId, CustomerInput), IManageCustomers {
  protected IPasswordHasher hasher;
  protected ISecretGenerator secrets;
  protected ICustomerMessenger messenger;

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy,
    IPasswordHasher hasher, ISecretGenerator secrets, ICustomerMessenger messenger) {
    super(repos, clock, audit, unitOfWork, policy);
    this.hasher = hasher;
    this.secrets = secrets;
    this.messenger = messenger;
  }

  protected override ICidRepository!(Customer, CustomerId) store() {
    return repos.customers;
  }

  protected override string term() {
    return "customer";
  }

  protected override string eventPrefix() {
    return "customer";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override CustomerInput toInput(const Customer e) {
    return CustomerInput(e.email, e.firstName, e.lastName, e.phone, e.locale, e.country, e.birthDate,
      cast(string) e.gender, e.segments.dup, e.profileData, cast(string) e.status, e.emailVerified, "");
  }

  protected override void fromInput(TenantId t, ref Customer e, CustomerInput i, bool creating, const Caller caller) {
    e.email = normalizeEmail(i.email);
    e.firstName = i.firstName.strip;
    e.lastName = i.lastName.strip;
    e.phone = i.phone.strip;
    e.locale = i.locale.strip.length ? i.locale.strip : "en";
    e.country = i.country.strip.toUpper;
    e.birthDate = i.birthDate.strip;
    e.gender = parseDomainEnumOr!Gender(i.gender, Gender.unspecified, "gender");
    e.segments = cleanList(i.segments);
    e.profileData = requireJsonObject(i.profileData, "profileData");
    e.status = parseDomainEnumOr!CustomerStatus(i.status, CustomerStatus.active, "status");
    if (i.emailVerified && !e.emailVerified) {
      e.emailVerified = true;
      e.emailVerifiedAt = now;
      e.verificationHash = "";
    } else if (!i.emailVerified) {
      e.emailVerified = false;
      e.emailVerifiedAt = 0;
    }
    if (i.password.length) {
      requireCustomerPassword(i.password, activePolicyOf(t), e.email);
      e.passwordHash = hasher.hash(i.password);
      e.passwordChangedAt = now;
    }
    if (creating)
      e.source = RegistrationSource.admin;
  }

  protected override void beforeSave(TenantId t, ref Customer e, bool creating, const string[] changed,
    const Caller caller) {
    auto other = repos.customers.findByEmail(t, e.email);
    if (!other.isNull && other.id != e.id)
      throw CidException.conflict("rule.emailExists", e.email);
    requireMinimumAge(t, e.birthDate);
    if (creating) {
      auto limit = tenantQuotaOf(t).customers;
      if (TenantQuota.exceeded(limit, repos.customers.countAll(t)))
        throw CidException.ruleViolation("rule.quotaCustomers", t.value, limit.to!string);
      return;
    }
    if (changed.canFind("email") && !changed.canFind("emailVerified")) {
      e.emailVerified = false;
      e.emailVerifiedAt = 0;
    }
    if (changed.canFind("status")) {
      if (e.status == CustomerStatus.locked || e.status == CustomerStatus.disabled)
        endSessions(t, e.id, SessionStatus.revoked, cast(string) e.status);
      recordEvent(t, e.id, CustomerAction.statusChanged, caller.user, ClientInfo.init, cast(string) e.status);
    }
    auto profile = changed.filter!(f => f != "status" && f != "password").map!apiName.array;
    if (profile.length)
      recordEvent(t, e.id, CustomerAction.profileUpdated, caller.user, ClientInfo.init, profile.join(","));
    if (changed.canFind("password"))
      recordEvent(t, e.id, CustomerAction.passwordChanged, caller.user, ClientInfo.init, "customer care");
  }

  protected override void afterCreate(TenantId t, ref Customer e, const Caller caller) {
    recordEvent(t, e.id, CustomerAction.registered, caller.user, ClientInfo.init, "customer care");
  }

  /// Erasure: sessions, identities, consents and activity go with the customer.
  protected override Json beforeRemove(TenantId t, const Customer e, const Caller caller) {
    return eraseCustomerData(repos, t, e.id);
  }

  /// A birth date must meet the minimum age of the active site policy.
  protected void requireMinimumAge(TenantId t, string birthDate) {
    auto at = now;
    auto birth = birthDateTime(birthDate, at);
    auto minimum = activePolicyOf(t).minimumAge;
    if (birth > 0 && minimum > 0 && ageAt(birth, at) < minimum)
      throw CidException.ruleViolation("rule.minimumAge", minimum.to!string);
  }

  override Customer get(TenantId t, CustomerId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Customer[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Customer lock(TenantId t, CustomerId id, string reason, const Caller caller) {
    caller.require(supportScope);
    auto c = get(t, id, caller);
    requireMaxLength(reason, 500, "lockReason");
    if (c.status == CustomerStatus.locked)
      return c;
    c.status = CustomerStatus.locked;
    c.lockReason = reason.strip;
    stampUpdated(c, caller.user, now);
    batch(() {
      repos.customers.save(c);
      endSessions(t, c.id, SessionStatus.revoked, "locked");
      recordEvent(t, c.id, CustomerAction.locked, caller.user, ClientInfo.init, c.lockReason);
    });
    emit("customer.locked", t, caller.user, c.id.value);
    return c;
  }

  Customer unlock(TenantId t, CustomerId id, const Caller caller) {
    caller.require(supportScope);
    auto c = get(t, id, caller);
    if (c.status != CustomerStatus.locked && !c.isTemporarilyLockedAt(now))
      throw CidException.ruleViolation("rule.customerNotLocked", c.email);
    if (c.status == CustomerStatus.locked)
      c.status = c.emailVerified || !activePolicyOf(t).emailVerificationRequired ? CustomerStatus.active
        : CustomerStatus.pending;
    c.lockedUntil = 0;
    c.failedLogins = 0;
    c.lockReason = "";
    stampUpdated(c, caller.user, now);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.unlocked, caller.user, ClientInfo.init);
    });
    emit("customer.unlocked", t, caller.user, c.id.value);
    return c;
  }

  Customer markVerified(TenantId t, CustomerId id, const Caller caller) {
    caller.require(supportScope);
    auto c = get(t, id, caller);
    if (c.emailVerified)
      return c;
    c.emailVerified = true;
    c.emailVerifiedAt = now;
    c.verificationHash = "";
    c.verificationExpiresAt = 0;
    if (c.status == CustomerStatus.pending)
      c.status = CustomerStatus.active;
    stampUpdated(c, caller.user, now);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.verified, caller.user, ClientInfo.init, "customer care");
    });
    emit("customer.verified", t, caller.user, c.id.value);
    return c;
  }

  CodeResult sendPasswordReset(TenantId t, CustomerId id, const Caller caller) {
    caller.require(supportScope);
    auto c = get(t, id, caller);
    if (c.status == CustomerStatus.disabled)
      throw CidException.ruleViolation("rule.customerDisabled", c.email);
    auto r = issueCode(t, c, "passwordReset", now, activePolicyOf(t).verificationHours, secrets, messenger,
      policy.revealCodes);
    stampUpdated(c, caller.user, now);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.passwordResetRequested, caller.user, ClientInfo.init, "customer care");
    });
    emit("customer.resetSent", t, caller.user, c.id.value);
    return r;
  }

  size_t revokeSessions(TenantId t, CustomerId id, string reason, const Caller caller) {
    caller.require(supportScope);
    auto c = get(t, id, caller);
    size_t n;
    batch(() {
      n = endSessions(t, c.id, SessionStatus.revoked, reason.strip.length ? reason.strip : "customer care");
      if (n > 0)
        recordEvent(t, c.id, CustomerAction.sessionRevoked, caller.user, ClientInfo.init, n.to!string);
    });
    if (n > 0)
      emit("session.revoked", t, caller.user, c.id.value, Json(["sessions": Json(n)]));
    return n;
  }

  Json exportData(TenantId t, CustomerId id, const Caller caller) @trusted {
    caller.require(manageScope);
    auto c = get(t, id, caller);
    Json rows(E)(E[] items, Json delegate(E) @safe row) {
      auto a = Json.emptyArray;
      foreach (x; items)
        a ~= row(x);
      return a;
    }

    auto doc = Json.emptyObject;
    doc["format"] = exportFormat;
    doc["exportedAt"] = isoTimeText(now);
    doc["tenant"] = t.value;
    auto p = Json.emptyObject;
    p["id"] = c.id.value;
    p["email"] = c.email;
    p["emailVerified"] = c.emailVerified;
    p["firstName"] = c.firstName;
    p["lastName"] = c.lastName;
    p["phone"] = c.phone;
    p["locale"] = c.locale;
    p["country"] = c.country;
    p["birthDate"] = c.birthDate;
    p["gender"] = cast(string) c.gender;
    auto segments = Json.emptyArray;
    foreach (x; c.segments)
      segments ~= Json(x);
    p["segments"] = segments;
    p["profileData"] = c.profileData.length ? parseJsonString(c.profileData) : Json.emptyObject;
    p["status"] = cast(string) c.status;
    p["source"] = cast(string) c.source;
    p["registeredAt"] = isoTimeText(c.createdAt.toStdTime);
    p["lastLoginAt"] = isoTimeText(c.lastLoginAt);
    p["lastLoginIp"] = c.lastLoginIp;
    p["logins"] = c.loginCount;
    doc["customer"] = p;
    doc["identities"] = rows(repos.identities.findByReference(t, "customerId", c.id.value), (SocialIdentity x) => Json([
        "provider": Json(x.providerId), "providerType": Json(cast(string) x.providerType),
        "externalId": Json(x.externalId), "email": Json(x.email), "linkedAt": Json(isoTimeText(x.linkedAt))
      ]));
    doc["consents"] = rows(repos.consents.findByReference(t, "customerId", c.id.value), (ConsentRecord x) => Json([
        "statement": Json(x.statementId), "version": Json(x.statementVersion), "status": Json(cast(string) x.status),
        "source": Json(cast(string) x.source), "grantedAt": Json(isoTimeText(x.grantedAt)),
        "withdrawnAt": Json(isoTimeText(x.withdrawnAt)), "ipAddress": Json(x.ipAddress)
      ]));
    doc["sessions"] = rows(repos.sessions.findByReference(t, "customerId", c.id.value), (CustomerSession x) => Json([
        "id": Json(x.id.value), "method": Json(cast(string) x.method), "status": Json(cast(string) x.status),
        "startedAt": Json(isoTimeText(x.startedAt)), "ipAddress": Json(x.ipAddress), "userAgent": Json(x.userAgent)
      ]));
    doc["activity"] = rows(repos.events.findByReference(t, "customerId", c.id.value), (CustomerEvent x) => Json([
        "at": Json(isoTimeText(x.createdAt.toStdTime)), "action": Json(cast(string) x.action),
        "success": Json(x.success), "ipAddress": Json(x.ipAddress), "details": Json(x.details)
      ]));
    recordEvent(t, c.id, CustomerAction.dataExported, caller.user, ClientInfo.init);
    emit("customer.exported", t, caller.user, c.id.value);
    return doc;
  }
}

class ManageSessionsUseCase : CidInteractor, IManageSessions {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  CustomerSession get(TenantId t, CustomerSessionId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.sessions.findById(t, id), "session", id.value);
  }

  CustomerSession[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.sessions.findAll(t);
  }

  CustomerSession revoke(TenantId t, CustomerSessionId id, string reason, const Caller caller) {
    caller.require(supportScope);
    auto s = get(t, id, caller);
    if (!s.end(SessionStatus.revoked, now, reason.strip.length ? reason.strip : "customer care"))
      throw CidException.ruleViolation("rule.sessionEnded", id.value);
    batch(() {
      repos.sessions.save(s);
      recordEvent(t, s.customerId, CustomerAction.sessionRevoked, caller.user, ClientInfo.init, s.endReason);
    });
    emit("session.revoked", t, caller.user, s.customerId.value, Json(["session": Json(id.value)]));
    return s;
  }
}

class ManageIdentitiesUseCase : ResourceInteractor!(SocialIdentity, SocialIdentityId, IdentityLinkInput), IManageIdentities {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ICidRepository!(SocialIdentity, SocialIdentityId) store() {
    return repos.identities;
  }

  protected override string term() {
    return "identity";
  }

  protected override string eventPrefix() {
    return "identity";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override string[] immutableAttributes() {
    return ["customerId", "providerId", "externalId"];
  }

  protected override IdentityLinkInput toInput(const SocialIdentity e) {
    return IdentityLinkInput(e.customerId.value, e.providerId, e.externalId, e.email, e.displayName);
  }

  protected override void fromInput(TenantId t, ref SocialIdentity e, IdentityLinkInput i, bool creating,
    const Caller caller) {
    e.customerId = customerOf(t, i.customerId).id;
    auto p = providerOf(t, i.providerId);
    e.providerId = p.id.value;
    e.providerType = p.providerType;
    e.externalId = i.externalId.strip;
    e.email = normalizeEmail(i.email);
    e.displayName = i.displayName.strip;
    if (creating)
      e.linkedAt = now;
  }

  protected override void beforeSave(TenantId t, ref SocialIdentity e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (other; repos.identities.findByReference(t, "providerId", e.providerId)) {
      if (other.id == e.id)
        continue;
      if (other.externalId == e.externalId)
        throw CidException.conflict("rule.identityLinked", e.externalId, other.customerId.value);
      if (other.customerId == e.customerId)
        throw CidException.conflict("rule.providerLinked", e.providerId);
    }
  }

  protected override void afterCreate(TenantId t, ref SocialIdentity e, const Caller caller) {
    recordEvent(t, e.customerId, CustomerAction.identityLinked, caller.user, ClientInfo.init, e.providerId);
  }

  /// The last way to log in (no password, no other identity) stays.
  protected override Json beforeRemove(TenantId t, const SocialIdentity e, const Caller caller) {
    auto c = repos.customers.findById(t, e.customerId);
    if (!c.isNull && !c.hasPassword && repos.identities.countByReference(t, "customerId", e.customerId.value) <= 1)
      throw CidException.ruleViolation("rule.lastLoginMethod", c.email);
    recordEvent(t, e.customerId, CustomerAction.identityUnlinked, caller.user, ClientInfo.init, e.providerId);
    return Json(["customer": Json(e.customerId.value), "provider": Json(e.providerId)]);
  }

  override SocialIdentity get(TenantId t, SocialIdentityId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override SocialIdentity[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageConsentsUseCase : CidInteractor, IManageConsents {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  ConsentRecord get(TenantId t, ConsentRecordId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.consents.findById(t, id), "consent", id.value);
  }

  ConsentRecord[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.consents.findAll(t);
  }

  /// The record of a customer for a statement (ConsentRecord.init if none).
  protected ConsentRecord recordOf(TenantId t, CustomerId customer, string statementId) {
    foreach (r; repos.consents.findByReference(t, "customerId", customer.value))
      if (r.statementId == statementId)
        return r;
    return ConsentRecord.init;
  }

  ConsentRecord decide(ConsentDecision d) {
    d.caller.requireAny(supportScope, authenticateScope);
    auto t = d.tenantId;
    auto c = customerOf(t, d.customerId);
    auto s = statementOf(t, d.statementId);
    requireMaxLength(d.note, 1000, "note");
    auto r = recordOf(t, c.id, s.id.value);
    auto at = now;
    if (d.grant) {
      if (!s.active)
        throw CidException.ruleViolation("rule.statementInactive", s.id.value);
      if (r.isNull)
        stampCreated!(ConsentRecord, ConsentRecordId)(r, t, d.caller.user, newResourceId(), nextTime);
      else
        stampUpdated(r, d.caller.user, at);
      r.customerId = c.id;
      r.statementId = s.id.value;
      r.statementVersion = s.version_;
      r.status = ConsentStatus.granted;
      r.grantedAt = at;
      r.withdrawnAt = 0;
      r.expiresAt = consentExpiry(s, at);
    } else {
      if (r.isNull || r.status == ConsentStatus.withdrawn)
        throw CidException.ruleViolation("rule.consentNotGranted", s.id.value);
      stampUpdated(r, d.caller.user, at);
      r.status = ConsentStatus.withdrawn;
      r.withdrawnAt = at;
    }
    r.source = d.source;
    r.ipAddress = d.client.ipAddress.length > 64 ? d.client.ipAddress[0 .. 64] : d.client.ipAddress;
    r.locale = c.locale;
    r.note = d.note.strip;
    r.validate();
    batch(() {
      repos.consents.save(r);
      recordEvent(t, c.id, d.grant ? CustomerAction.consentGranted : CustomerAction.consentWithdrawn, d.caller.user,
        d.client, s.id.value ~ " " ~ s.version_);
    });
    emit(d.grant ? "consent.granted" : "consent.withdrawn", t, d.caller.user, c.id.value, Json([
        "statement": Json(s.id.value), "version": Json(s.version_), "source": Json(cast(string) d.source)
      ]));
    return r;
  }

  ConsentOverview[] overview(TenantId t, CustomerId id, const Caller caller) {
    caller.require(readScope);
    auto c = customerOf(t, id.value);
    auto records = repos.consents.findByReference(t, "customerId", c.id.value);
    auto at = now;
    ConsentOverview[] items;
    foreach (s; repos.statements.findAll(t)) {
      ConsentRecord r;
      foreach (x; records)
        if (x.statementId == s.id.value)
          r = x;
      if (!s.active && r.isNull)
        continue;
      items ~= ConsentOverview(s, r, consentStateOf(s, r, at));
    }
    return items;
  }
}

class CustomerEventsUseCase : CidInteractor, ICustomerEvents {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  CustomerEvent get(TenantId t, CustomerEventId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.events.findById(t, id), "event", id.value);
  }

  /// Newest first.
  CustomerEvent[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto items = repos.events.findAll(t);
    items.reverse();
    return items;
  }
}
