/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Login, sessions, own profile and password.
module uim.platform.agentry.application.usecases.access;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

///
/// Unknown users, wrong passwords and locked accounts get the same answer, so
/// the login does not reveal which users exist. Tokens carry the session
/// version of the user: a new password or a lock ends all sessions at once.

struct AccessPolicy {
  int maxFailedLogins = 5;
  int lockMinutes = 15;
  size_t minPasswordLength = 10;
}

class AccessUseCase : IAccess {
  protected IEntityRepository!UserAccount users;
  protected IEntityRepository!Role roles;
  protected ITenantDirectory tenants;
  protected IPasswordHasher hasher;
  protected ITokenIssuer issuer;
  protected IAuditTrail audit;
  protected IAgentryEventPublisher events;
  protected AccessPolicy policy;
  protected string dummyHash; /// verified for unknown users: same effort, same answer time
  protected long[string] loggedOut; /// token id → expiry (unix time)

  this(IEntityRepository!UserAccount users, IEntityRepository!Role roles, ITenantDirectory tenants,
    IPasswordHasher hasher, ITokenIssuer issuer, IAuditTrail audit, IAgentryEventPublisher events, AccessPolicy policy) {
    this.users = users;
    this.roles = roles;
    this.tenants = tenants;
    this.hasher = hasher;
    this.issuer = issuer;
    this.audit = audit;
    this.events = events;
    this.policy = policy;
  }

  SessionResult login(LoginRequest r) {
    auto name = normalizeUserName(r.userName);
    auto user = r.tenantId.isNull || !isValidKey(name) ? UserAccount.init : users.findById(r.tenantId, UserAccountId(name));
    if (r.password.length > maxPasswordLength)
      return refused(r.tenantId, name, "password too long", !user.isNull);
    if (user.isNull) {
      if (dummyHash.length == 0)
        dummyHash = hasher.hash("timing equalizer 1");
      hasher.verify(r.password, dummyHash);
      return refused(r.tenantId, name, "unknown user", false);
    }
    auto matches = hasher.verify(r.password, user.passwordHash);
    auto now = nowStdTime();
    if (user.isLockedAt(now))
      return refused(r.tenantId, name, "locked", true);
    if (!matches) {
      user.failedLogins++;
      if (user.failedLogins >= policy.maxFailedLogins) {
        user.failedLogins = 0;
        user.lockedUntil = now + policy.lockMinutes * 600_000_000L;
        events.publish(AgentryTopics.userLocked, Json.emptyObject.set("tenantId", r.tenantId.idText).set("id", name)
            .set("subject", name));
      }
      users.update(user);
      return refused(r.tenantId, name, user.lockedUntil > now ? "wrong password, now locked" : "wrong password", true);
    }
    // only somebody who knows the password learns more than "invalid"
    if (!tenants.isActive(r.tenantId))
      return SessionResult.failure("TenantSuspended", "The tenant is suspended");
    if (scopesOf(user).length == 0)
      return SessionResult.failure("NoAuthorization", "The user has no roles");

    user.failedLogins = 0;
    user.lockedUntil = 0;
    user.lastLoginAt = now;
    if (hasher.needsRehash(user.passwordHash))
      user.passwordHash = hasher.hash(r.password);
    users.update(user);
    audit.record(r.tenantId, name, "login.succeeded", name);
    return sessionOf(user);
  }

  SessionResult resume(SessionClaims claims) {
    auto user = claims.tenantId.isNull || claims.userName.length == 0 ? UserAccount.init
      : users.findById(claims.tenantId, UserAccountId(claims.userName));
    if (user.isNull || user.locked || user.sessionVersion != claims.sessionVersion || claims.tokenId in loggedOut)
      return SessionResult.failure("SessionExpired", "The session is no longer valid");
    SessionResult r;
    r.success = true;
    r.user = user;
    r.scopes = scopesOf(user); // the current roles, not those at login
    return r;
  }

  void logout(SessionClaims claims) {
    import std.datetime.systime : Clock;

    auto now = (() @trusted => Clock.currTime.toUnixTime)();
    foreach (id; loggedOut.keys)
      if (loggedOut[id] < now)
        loggedOut.remove(id);
    if (claims.tokenId.length)
      loggedOut[claims.tokenId] = claims.expiresAt + 60;
    audit.record(claims.tenantId, claims.userName, "logout", claims.userName);
  }

  SessionResult changePassword(TenantId tenantId, string userName, string currentPassword, string newPassword) {
    auto user = users.findById(tenantId, UserAccountId(userName));
    if (user.isNull || currentPassword.length > maxPasswordLength || !hasher.verify(currentPassword, user.passwordHash)) {
      audit.record(tenantId, userName, "password.change", userName, "wrong current password", false);
      return SessionResult.failure("WrongPassword", "The current password is wrong");
    }
    if (newPassword == currentPassword)
      return SessionResult.failure("SamePassword", "The new password must differ from the current one");
    auto problem = passwordProblem(newPassword, userName, policy.minPasswordLength);
    if (problem.length)
      return SessionResult.failure("WeakPassword", problem);
    setPassword(user, newPassword);
    user.mustChangePassword = false;
    touch(user, UserId(userName));
    users.update(user);
    audit.record(tenantId, userName, "password.change", userName);
    return sessionOf(user);
  }

  UsecaseResult updateProfile(TenantId tenantId, string userName, string displayName, string email, string language) {
    auto user = users.findById(tenantId, UserAccountId(userName));
    if (user.isNull)
      return notFound("User", userName);
    if (email.length && !AgentryValidator.isEmail(email))
      return invalid("email is not a valid e-mail address");
    if (!supportedLanguages.canFind(language))
      return invalid("language must be one of " ~ supportedLanguages.join(", "));
    user.displayName = displayName.strip.length ? displayName.strip : userName;
    user.email = email;
    user.language = language;
    touch(user, UserId(userName));
    users.update(user);
    return succeeded(userName, "Profile updated");
  }

  string bootstrapTenant(TenantId tenantId, string adminName, string password, string email, bool mustChange) {
    foreach (d; builtInRoles)
      if (!roles.existsById(tenantId, RoleId(d.id))) {
        auto r = Role(tenantId, RoleId(d.id));
        r.name = d.name;
        r.description = d.description;
        r.scopes = d.scopes;
        r.builtIn = true;
        roles.save(r);
      }
    if (!users.isEmpty(tenantId))
      return "";
    auto initial = password.length ? password : issuer.randomSecret() ~ "7a";
    auto admin = UserAccount(tenantId, UserAccountId(normalizeUserName(adminName)));
    admin.displayName = "Administrator";
    admin.email = email;
    admin.roles = [administratorRole];
    admin.mustChangePassword = mustChange;
    admin.passwordHash = hasher.hash(initial);
    users.save(admin);
    audit.record(tenantId, "system", "tenant.bootstrap", admin.id.value);
    return initial;
  }

  UsecaseResult resetPassword(TenantId tenantId, string userName, string newPassword) {
    auto user = users.findById(tenantId, UserAccountId(normalizeUserName(userName)));
    if (user.isNull)
      return notFound("User", userName);
    auto secret = newPassword.length ? newPassword : issuer.randomSecret() ~ "7a";
    auto problem = passwordProblem(secret, user.id.value, policy.minPasswordLength);
    if (problem.length)
      return invalid(problem);
    setPassword(user, secret);
    user.locked = false;
    user.mustChangePassword = true;
    users.update(user);
    audit.record(tenantId, "cli", "password.reset", user.id.value);
    return succeeded(user.id.value, "Password reset", 200, Json.emptyObject.set("password", secret));
  }

  // ── helpers ────────────────────────────────────────────────────────────
  protected string[] scopesOf(const UserAccount user) {
    return effectiveScopes(roles.findByTenant(user.tenantId), user.roles);
  }

  protected void setPassword(ref UserAccount user, string password) {
    user.passwordHash = hasher.hash(password);
    user.failedLogins = 0;
    user.lockedUntil = 0;
    user.sessionVersion++;
  }

  protected SessionResult sessionOf(const UserAccount user) {
    SessionResult r;
    r.success = true;
    r.user = users.findById(user.tenantId, user.id);
    r.scopes = scopesOf(user);
    r.token = issuer.issue(user, r.scopes, r.expiresIn);
    return r;
  }

  /// known: the tenant exists and may keep the audit entry (unknown tenants must not fill the storage).
  protected SessionResult refused(TenantId tenantId, string name, string reason, bool known) {
    if (known || !users.isEmpty(tenantId))
      audit.record(tenantId, name, "login.failed", name, reason, false);
    return SessionResult.failure("InvalidCredentials", "User name or password is wrong, or the user is locked");
  }
}

///
unittest {
  mixin(ShowTest!("AccessUseCase"));

  AgentryConfig cfg;
  cfg.storage = "memory";
  cfg.passwordIterations = 1000;
  cfg.maxFailedLogins = 2;
  auto ports = buildContainer(cfg).ports;
  auto access = ports.access;
  auto t = TenantId("default");
  auto admin = UserId("admin");
  access.bootstrapTenant(t, "admin", "First-pass-2026", "", false);
  assert(access.bootstrapTenant(t, "admin", "Other-pass-2026", "", false) == ""); // never overwrites users

  assert(access.login(LoginRequest(t, " ADMIN ", "First-pass-2026")).success);
  assert(access.login(LoginRequest(t, "nobody", "First-pass-2026")).errorCode == "InvalidCredentials");
  assert(access.login(LoginRequest(TenantId("t2"), "admin", "First-pass-2026")).errorCode == "InvalidCredentials");

  UserAccount u;
  u.tenantId = t;
  u.id = UserAccountId("ada");
  u.roles = ["viewer"];
  u.password = "initial-pass-1";
  assert(ports.users.create(u, admin).isSuccess);
  auto s = access.login(LoginRequest(t, "ada", "initial-pass-1"));
  assert(s.success && s.scopes == [readScope] && s.user.mustChangePassword);
  auto claims = SessionClaims(t, "ada", s.user.sessionVersion, "token-1", long.max / 2);
  assert(access.resume(claims).success);

  // two failures lock the user, even for the right password
  access.login(LoginRequest(t, "ada", "wrong"));
  access.login(LoginRequest(t, "ada", "wrong"));
  assert(access.login(LoginRequest(t, "ada", "initial-pass-1")).errorCode == "InvalidCredentials");

  // a new password unlocks and ends all sessions
  assert(access.changePassword(t, "ada", "initial-pass-1", "short").errorCode == "WeakPassword");
  assert(access.changePassword(t, "ada", "initial-pass-1", "second-pass-2").success);
  assert(!access.resume(claims).success);
  assert(access.login(LoginRequest(t, "ada", "second-pass-2")).success);

  // there is always an administrator
  assert(ports.users.remove(t, "admin", UserId("ada")).code == 422);

  // a suspended tenant: nobody gets in, and only those with the password learn why
  TenantEntry e;
  e.tenantId = t;
  e.id = TenantEntryId("acme");
  e.name = "Acme";
  e.adminPassword = "acme-first-1";
  assert(ports.tenants.create(e, admin).isSuccess);
  e = ports.tenants.get(t, "acme");
  e.status = TenantStatus.suspended;
  assert(ports.tenants.update(e, admin).isSuccess);
  assert(access.login(LoginRequest(TenantId("acme"), "admin", "acme-first-1")).errorCode == "TenantSuspended");
  assert(access.login(LoginRequest(TenantId("acme"), "admin", "guess")).errorCode == "InvalidCredentials");
  assert(ports.tenants.remove(t, "acme", admin).isSuccess);
  assert(ports.users.list(TenantId("acme")).length == 0);
}
