/// The customer flows of the sites and apps (Authenticate), ruled by the
/// active site policy:
///
///   register        open registration, unique e-mail, password rules,
///                   minimum age, required consents, quota of the plan;
///                   pending with a verification code if the policy wants
///                   verified e-mail addresses
///   verify          the code confirms the address (pending → active)
///   login           e-mail and password; unknown addresses and wrong
///                   passwords answer alike; failed logins lock the
///                   customer for lockoutMinutes after maxLoginAttempts
///   social login    by a linked identity, by the same verified e-mail
///                   (linkByEmail) or as a new customer (allowRegistration)
///   sessions        random tokens returned once, stored as SHA-256
///                   digests, sessionMinutes long; pending consents are
///                   reported (re-consent after new statement versions)
///   password reset  a code (verificationHours valid) sets a new password
///                   and ends all sessions
///
/// One-time codes go out through the customer messenger; only with
/// revealCodes (development) are they returned to the caller.
module uim.platform.customer_identity.application.usecases.flows;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class CustomerFlowsUseCase : CidInteractor, ICustomerFlows {
  protected IPasswordHasher hasher;
  protected ISecretGenerator secrets;
  protected ICustomerMessenger messenger;
  protected ManageConsentsUseCase consents;
  protected string dummyHash; /// verified for unknown addresses (equal timing)

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy,
    IPasswordHasher hasher, ISecretGenerator secrets, ICustomerMessenger messenger, ManageConsentsUseCase consents) {
    super(repos, clock, audit, unitOfWork, policy);
    this.hasher = hasher;
    this.secrets = secrets;
    this.messenger = messenger;
    this.consents = consents;
  }

  // ── registration ─────────────────────────────────────────────────────────

  RegistrationResult register(RegistrationRequest r) {
    r.caller.require(authenticateScope);
    auto t = r.tenantId;
    auto site = activePolicyOf(t);
    if (!site.registrationOpen)
      throw CidException.ruleViolation("rule.registrationClosed");
    auto email = normalizeEmail(r.email);
    requireText(email, "email");
    if (!isValidEmail(email))
      throw CidException.invalid("error.invalidEmail", r.email);
    if (!repos.customers.findByEmail(t, email).isNull)
      throw CidException.conflict("rule.emailExists", email);
    requireCustomerPassword(r.password, site, email);
    requireCustomerQuota(t);

    // consents: known, active statements; every required one must be given
    auto granted = cleanList(r.consents);
    ConsentStatement[] statements;
    foreach (id; granted) {
      auto s = statementOf(t, id);
      if (!s.active)
        throw CidException.ruleViolation("rule.statementInactive", s.id.value);
      statements ~= s;
    }
    auto missing = repos.statements.findAll(t).filter!(s => s.active && s.required && !granted.canFind(s.id.value))
      .map!(s => s.name).array;
    if (missing.length)
      throw CidException.ruleViolation("rule.consentRequired", missing.join(", "));

    auto at = now;
    Customer c;
    stampCreated!(Customer, CustomerId)(c, t, r.caller.user, newResourceId(), nextTime);
    c.email = email;
    c.firstName = r.firstName.strip;
    c.lastName = r.lastName.strip;
    c.phone = r.phone.strip;
    c.locale = r.locale.strip.length ? r.locale.strip : "en";
    c.country = r.country.strip.toUpper;
    c.birthDate = r.birthDate.strip;
    c.profileData = requireJsonObject(r.profileData, "profileData");
    auto birth = birthDateTime(c.birthDate, at);
    if (birth > 0 && site.minimumAge > 0 && ageAt(birth, at) < site.minimumAge)
      throw CidException.ruleViolation("rule.minimumAge", site.minimumAge.to!string);
    c.source = RegistrationSource.site;
    c.status = site.emailVerificationRequired ? CustomerStatus.pending : CustomerStatus.active;
    c.passwordHash = hasher.hash(r.password);
    c.passwordChangedAt = at;
    c.validate();

    RegistrationResult result;
    result.verificationRequired = site.emailVerificationRequired;
    batch(() {
      if (site.emailVerificationRequired)
        result.verificationCode = issueCode(t, c, "verification", at, site.verificationHours, secrets, messenger,
          policy.revealCodes).code;
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.registered, r.caller.user, r.client, "site");
      foreach (s; statements)
        consents.decide(ConsentDecision(t, r.caller.copy, c.id.value, s.id.value, true, ConsentSource.registration, "",
          r.client));
    });
    emit("customer.registered", t, r.caller.user, c.id.value, Json([
        "source": Json("site"), "consents": Json(granted.length)
      ]));
    result.customer = repos.customers.findById(t, c.id);
    return result;
  }

  Customer verifyEmail(TenantId t, string email, string code, const Caller caller, ClientInfo client) {
    caller.require(authenticateScope);
    auto c = repos.customers.findByEmail(t, normalizeEmail(email));
    if (c.isNull || c.emailVerified || c.verificationExpiresAt <= now || !digestEquals(tokenDigest(code),
        c.verificationHash)) {
      if (!c.isNull && !c.emailVerified)
        recordEvent(t, c.id, CustomerAction.verified, caller.user, client, "invalid code", false);
      throw CidException.ruleViolation("auth.invalidCode");
    }
    c.emailVerified = true;
    c.emailVerifiedAt = now;
    c.verificationHash = "";
    c.verificationExpiresAt = 0;
    if (c.status == CustomerStatus.pending)
      c.status = CustomerStatus.active;
    stampUpdated(c, caller.user, now);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.verified, caller.user, client);
    });
    emit("customer.verified", t, caller.user, c.id.value);
    return c;
  }

  CodeResult sendVerification(TenantId t, string email, const Caller caller) {
    caller.requireAny(authenticateScope, supportScope);
    auto c = repos.customers.findByEmail(t, normalizeEmail(email));
    if (c.isNull || c.emailVerified || c.status == CustomerStatus.disabled)
      return CodeResult.init; // no hint whether the address is known
    auto r = issueCode(t, c, "verification", now, activePolicyOf(t).verificationHours, secrets, messenger,
      policy.revealCodes);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.verificationSent, caller.user, ClientInfo.init);
    });
    return r;
  }

  // ── logins and sessions ──────────────────────────────────────────────────

  SessionResult login(CustomerLoginRequest r) {
    r.caller.require(authenticateScope);
    auto t = r.tenantId;
    auto site = activePolicyOf(t);
    auto email = normalizeEmail(r.email);
    auto c = email.length ? repos.customers.findByEmail(t, email) : Customer.init;
    auto at = now;
    if (c.isNull) {
      if (dummyHash.length == 0)
        dummyHash = hasher.hash("dummy password for timing");
      hasher.verify(r.password, dummyHash);
      emit("customerLogin.failed", t, r.caller.user, email.length > 64 ? email[0 .. 64] : email, Json([
          "reason": Json("unknown")
        ]));
      throw CidException.unauthorized("auth.invalidCredentials");
    }
    if (c.status == CustomerStatus.locked || c.isTemporarilyLockedAt(at)) {
      recordEvent(t, c.id, CustomerAction.loginFailed, r.caller.user, r.client, "locked", false);
      emit("customerLogin.failed", t, r.caller.user, c.id.value, Json(["reason": Json("locked")]));
      throw CidException.unauthorized("auth.customerLocked");
    }
    if (!c.hasPassword || !hasher.verify(r.password, c.passwordHash)) {
      auto locked = c.recordFailure(at, cast(int) site.maxLoginAttempts, site.lockoutMinutes * 60);
      batch(() {
        repos.customers.save(c);
        recordEvent(t, c.id, CustomerAction.loginFailed, r.caller.user, r.client, "password", false);
        if (locked)
          recordEvent(t, c.id, CustomerAction.locked, r.caller.user, r.client, "failed logins");
      });
      emit(locked ? "customerLogin.locked" : "customerLogin.failed", t, r.caller.user, c.id.value, Json([
          "reason": Json("password")
        ]));
      throw CidException.unauthorized("auth.invalidCredentials");
    }
    requireLoginAllowed(t, c, r.caller, r.client);
    if (hasher.needsRehash(c.passwordHash))
      c.passwordHash = hasher.hash(r.password);
    return openSession(t, c, LoginMethod.password, "", r.caller, r.client);
  }

  SessionResult socialLogin(SocialLoginRequest r) {
    r.caller.require(authenticateScope);
    auto t = r.tenantId;
    auto site = activePolicyOf(t);
    if (!site.socialLoginEnabled)
      throw CidException.ruleViolation("rule.socialLoginDisabled");
    auto p = providerOf(t, r.providerId);
    if (!p.isActive)
      throw CidException.ruleViolation("rule.providerInactive", p.id.value);
    auto externalId = r.externalId.strip;
    requireText(externalId, "externalId");
    requireMaxLength(externalId, 256, "externalId");

    SocialIdentity identity;
    foreach (x; repos.identities.findByReference(t, "providerId", p.id.value))
      if (x.externalId == externalId)
        identity = x;
    Customer c;
    SessionResult result;
    auto at = now;
    auto claimedEmail = normalizeEmail(r.claims.get("email", ""));
    batch(() {
      if (!identity.isNull)
        c = customerOf(t, identity.customerId.value);
      else {
        auto existing = claimedEmail.length ? repos.customers.findByEmail(t, claimedEmail) : Customer.init;
        if (!existing.isNull) {
          if (!p.linkByEmail || !existing.emailVerified)
            throw CidException.ruleViolation("rule.linkRequired", claimedEmail);
          c = existing;
          result.linked = true;
        } else {
          if (!p.allowRegistration)
            throw CidException.ruleViolation("rule.providerNoRegistration", p.id.value);
          requireCustomerQuota(t);
          stampCreated!(Customer, CustomerId)(c, t, r.caller.user, newResourceId(), nextTime);
          applyClaims(c, r.claims, p.attributeMapping);
          if (c.email.length == 0)
            throw CidException.ruleViolation("rule.emailClaim", p.id.value);
          c.source = p.isFederation ? RegistrationSource.federation : RegistrationSource.social;
          c.status = CustomerStatus.active;
          c.emailVerified = p.isFederation || r.claims.get("email_verified", "") == "true";
          c.emailVerifiedAt = c.emailVerified ? at : 0;
          c.validate();
          repos.customers.save(c);
          recordEvent(t, c.id, CustomerAction.registered, r.caller.user, r.client, p.id.value);
          emit("customer.registered", t, r.caller.user, c.id.value, Json(["source": Json(p.id.value)]));
          result.registered = true;
        }
        stampCreated!(SocialIdentity, SocialIdentityId)(identity, t, r.caller.user, newResourceId(), nextTime);
        identity.customerId = c.id;
        identity.providerId = p.id.value;
        identity.providerType = p.providerType;
        identity.externalId = externalId;
        identity.email = claimedEmail;
        identity.displayName = r.claims.get("name", "").strip;
        identity.linkedAt = at;
        identity.validate();
        recordEvent(t, c.id, CustomerAction.identityLinked, r.caller.user, r.client, p.id.value);
        emit("identity.linked", t, r.caller.user, c.id.value, Json(["provider": Json(p.id.value)]));
      }
      if (c.status == CustomerStatus.pending && result.linked)
        c.status = CustomerStatus.active;
      requireLoginAllowed(t, c, r.caller, r.client);
      identity.lastLoginAt = at;
      identity.logins++;
      repos.identities.save(identity);
      p.logins++;
      p.lastLoginAt = at;
      repos.providers.save(p);
    });
    auto session = openSession(t, c, p.isFederation ? LoginMethod.federation : LoginMethod.social, p.id.value,
      r.caller, r.client);
    session.registered = result.registered;
    session.linked = result.linked;
    return session;
  }

  SessionResult validateSession(TenantId t, string token, const Caller caller) {
    caller.require(authenticateScope);
    auto s = activeSession(t, token);
    auto c = customerOf(t, s.customerId.value);
    if (!c.canLoginAt(now)) {
      s.end(SessionStatus.revoked, now, cast(string) c.status);
      repos.sessions.save(s);
      throw CidException.unauthorized("auth.sessionInvalid");
    }
    s.lastSeenAt = now;
    repos.sessions.save(s);
    SessionResult r;
    r.customer = c;
    r.session = s;
    r.pendingConsents = pendingOf(t, c.id);
    return r;
  }

  void logout(TenantId t, string token, const Caller caller, ClientInfo client) {
    caller.require(authenticateScope);
    auto s = token.length ? repos.sessions.findByTokenHash(t, tokenDigest(token)) : CustomerSession.init;
    if (s.isNull || !s.end(SessionStatus.revoked, now, "logout"))
      return; // idempotent
    batch(() {
      repos.sessions.save(s);
      recordEvent(t, s.customerId, CustomerAction.logout, caller.user, client);
    });
  }

  // ── passwords ────────────────────────────────────────────────────────────

  CodeResult requestPasswordReset(TenantId t, string email, const Caller caller) {
    caller.requireAny(authenticateScope, supportScope);
    auto c = repos.customers.findByEmail(t, normalizeEmail(email));
    if (c.isNull || c.status == CustomerStatus.disabled)
      return CodeResult.init; // no hint whether the address is known
    auto r = issueCode(t, c, "passwordReset", now, activePolicyOf(t).verificationHours, secrets, messenger,
      policy.revealCodes);
    batch(() {
      repos.customers.save(c);
      recordEvent(t, c.id, CustomerAction.passwordResetRequested, caller.user, ClientInfo.init);
    });
    emit("customer.resetSent", t, caller.user, c.id.value);
    return r;
  }

  Customer completePasswordReset(TenantId t, string email, string code, string newPassword, const Caller caller,
    ClientInfo client) {
    caller.require(authenticateScope);
    auto c = repos.customers.findByEmail(t, normalizeEmail(email));
    if (c.isNull || c.resetExpiresAt <= now || !digestEquals(tokenDigest(code), c.resetHash)) {
      if (!c.isNull)
        recordEvent(t, c.id, CustomerAction.passwordReset, caller.user, client, "invalid code", false);
      throw CidException.ruleViolation("auth.invalidCode");
    }
    if (c.status == CustomerStatus.disabled)
      throw CidException.ruleViolation("rule.customerDisabled", c.email);
    requireCustomerPassword(newPassword, activePolicyOf(t), c.email);
    auto at = now;
    c.passwordHash = hasher.hash(newPassword);
    c.passwordChangedAt = at;
    c.resetHash = "";
    c.resetExpiresAt = 0;
    c.failedLogins = 0;
    c.lockedUntil = 0;
    if (!c.emailVerified) { // the code reached the address
      c.emailVerified = true;
      c.emailVerifiedAt = at;
      if (c.status == CustomerStatus.pending)
        c.status = CustomerStatus.active;
    }
    stampUpdated(c, caller.user, at);
    batch(() {
      repos.customers.save(c);
      endSessions(t, c.id, SessionStatus.revoked, "password reset");
      recordEvent(t, c.id, CustomerAction.passwordReset, caller.user, client);
    });
    emit("customer.passwordReset", t, caller.user, c.id.value);
    return c;
  }

  Customer changePassword(TenantId t, string token, string currentPassword, string newPassword, const Caller caller,
    ClientInfo client) {
    caller.require(authenticateScope);
    auto s = activeSession(t, token);
    auto c = customerOf(t, s.customerId.value);
    if (!c.hasPassword || !hasher.verify(currentPassword, c.passwordHash)) {
      recordEvent(t, c.id, CustomerAction.passwordChanged, caller.user, client, "wrong password", false);
      throw CidException.unauthorized("auth.wrongPassword");
    }
    requireCustomerPassword(newPassword, activePolicyOf(t), c.email);
    auto at = now;
    c.passwordHash = hasher.hash(newPassword);
    c.passwordChangedAt = at;
    stampUpdated(c, caller.user, at);
    batch(() {
      repos.customers.save(c);
      foreach (other; repos.sessions.findByReference(t, "customerId", c.id.value))
        if (other.id != s.id && other.end(SessionStatus.revoked, at, "password changed"))
          repos.sessions.save(other);
      recordEvent(t, c.id, CustomerAction.passwordChanged, caller.user, client);
    });
    emit("customer.passwordChanged", t, caller.user, c.id.value);
    return c;
  }

  ConsentRecord decideConsent(TenantId t, string token, string statementId, bool grant, const Caller caller,
    ClientInfo client) {
    caller.require(authenticateScope);
    auto s = activeSession(t, token);
    return consents.decide(ConsentDecision(t, caller.copy, s.customerId.value, statementId, grant,
        ConsentSource.profile, "", client));
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  /// The active session of a token (an expired one is marked expired).
  protected CustomerSession activeSession(TenantId t, string token) {
    auto s = token.length ? repos.sessions.findByTokenHash(t, tokenDigest(token)) : CustomerSession.init;
    if (s.isNull)
      throw CidException.unauthorized("auth.sessionInvalid");
    if (!s.isActiveAt(now)) {
      if (s.end(SessionStatus.expired, now, "lifetime"))
        repos.sessions.save(s);
      throw CidException.unauthorized("auth.sessionInvalid");
    }
    return s;
  }

  /// Pending, disabled or locked customers get no session.
  protected void requireLoginAllowed(TenantId t, ref Customer c, const Caller caller, ClientInfo client) {
    if (c.canLoginAt(now))
      return;
    auto key = c.status == CustomerStatus.pending ? "auth.emailNotVerified"
      : (c.status == CustomerStatus.disabled ? "auth.customerDisabled" : "auth.customerLocked");
    recordEvent(t, c.id, CustomerAction.loginFailed, caller.user, client, cast(string) c.status, false);
    emit("customerLogin.failed", t, caller.user, c.id.value, Json(["reason": Json(cast(string) c.status)]));
    throw CidException.unauthorized(key);
  }

  protected void requireCustomerQuota(TenantId t) {
    auto limit = tenantQuotaOf(t).customers;
    if (TenantQuota.exceeded(limit, repos.customers.countAll(t)))
      throw CidException.ruleViolation("rule.quotaCustomers", t.value, limit.to!string);
  }

  protected string[] pendingOf(TenantId t, CustomerId id) {
    return pendingConsents(repos.statements.findAll(t), repos.consents.findByReference(t, "customerId", id.value), now);
  }

  /// A new session for the customer (the token is returned once).
  protected SessionResult openSession(TenantId t, ref Customer c, LoginMethod method, string providerId,
    const Caller caller, ClientInfo client) {
    auto at = now;
    auto token = secrets.generate();
    CustomerSession s;
    stampCreated!(CustomerSession, CustomerSessionId)(s, t, caller.user, newResourceId(), nextTime);
    s.customerId = c.id;
    s.tokenHash = tokenDigest(token);
    s.method = method;
    s.providerId = providerId;
    s.ipAddress = client.ipAddress.length > 64 ? client.ipAddress[0 .. 64] : client.ipAddress;
    s.userAgent = client.userAgent.length > 512 ? client.userAgent[0 .. 512] : client.userAgent;
    s.device = client.device.length > 200 ? client.device[0 .. 200] : client.device;
    s.startedAt = at;
    s.lastSeenAt = at;
    s.expiresAt = plusSeconds(at, activePolicyOf(t).sessionMinutes * 60);
    s.validate();
    c.recordLogin(at, s.ipAddress);
    batch(() {
      repos.customers.save(c);
      repos.sessions.save(s);
      recordEvent(t, c.id, CustomerAction.loginSucceeded, caller.user, client, providerId.length ? providerId
        : cast(string) method);
    });
    emit("customerLogin.succeeded", t, caller.user, c.id.value, Json(["method": Json(cast(string) method)]));
    SessionResult r;
    r.customer = c;
    r.session = s;
    r.token = token;
    r.pendingConsents = pendingOf(t, c.id);
    return r;
  }
}
