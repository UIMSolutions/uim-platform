/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: registration with
/// required consents and e-mail verification, logins with lockout,
/// sessions, password reset and change, social and federated logins
/// (registration, linking by e-mail, sealed client secrets), consent
/// statements with versions, customer care (lock, unlock, revoke, export,
/// erasure), screen sets and site policies, applications with client
/// credentials, the tenant registry with quotas, the built-in login, the
/// OData engine with scope enforcement and German messages, notifications,
/// the central search, housekeeping, demo content and every storage
/// backend (MongoDB only with CUSTOMER_IDENTITY_TEST_MONGO_URI).
module customer_identity_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.customer_identity;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string password = "Sunshine-2026";

/// A container over the storage with the built-in login (fast hashing) and
/// the memory messenger (the tests read the codes sent to customers).
private CidContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  o["messenger"] = "memory";
  o["secretKey"] = secret;
  auto c = new CidContainer(loadCidConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(nowStdTime()));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private auto system() {
  return Caller.system;
}

private Caller site() {
  return as("web-shop", "Authenticate");
}

private MemoryCustomerMessenger outbox(CidContainer c) @trusted {
  return cast(MemoryCustomerMessenger) c.messenger;
}

private ClientInfo browser() {
  return ClientInfo("203.0.113.7", "Firefox/133.0", "desktop");
}

/// The consent statements of a shop: terms and privacy required, newsletter optional.
private void setUpStatements(CidContainer c) {
  auto cfg = as("ines", "Configure");
  c.ports.statements.create(createCommand(t, cfg, "terms", ConsentStatementInput("Terms", "", "termsOfService",
      "contract", "1.0.0", "", "I accept the terms.", true)));
  c.ports.statements.create(createCommand(t, cfg, "privacy", ConsentStatementInput("Privacy", "", "privacy",
      "legalObligation", "1.0.0", "", "I read the privacy statement.", true)));
  c.ports.statements.create(createCommand(t, cfg, "newsletter", ConsentStatementInput("Newsletter", "",
      "newsletter", "consent", "1.0.0", "", "Send me the newsletter.", false)));
}

private RegistrationResult register(CidContainer c, string email, string[] consents = ["terms", "privacy"]) {
  RegistrationRequest r;
  r.tenantId = t;
  r.caller = site;
  r.email = email;
  r.password = password;
  r.firstName = "Ada";
  r.lastName = "Lovelace";
  r.country = "gb";
  r.consents = consents;
  r.client = browser;
  return c.ports.flows.register(r);
}

private SessionResult login(CidContainer c, string email, string pw = password) {
  CustomerLoginRequest r;
  r.tenantId = t;
  r.caller = site;
  r.email = email;
  r.password = pw;
  r.client = browser;
  return c.ports.flows.login(r);
}

/// Register, verify, log in, change the password, reset it, log out — on any storage.
private void customerFlow(CidContainer c, ManualClock clock) {
  setUpStatements(c);
  with (c.ports) {
    assert(failsWith(CidErrorKind.ruleViolation, () { register(c, "ada@example.com", ["terms"]); }), "privacy is required");
    assert(failsWith(CidErrorKind.invalid, () {
        RegistrationRequest r;
        r.tenantId = t;
        r.caller = site;
        r.email = "weak@example.com";
        r.password = "password";
        r.consents = ["terms", "privacy"];
        flows.register(r);
      }), "the site policy wants letters and digits or special characters");
    assert(failsWith(CidErrorKind.forbidden, () {
        RegistrationRequest r;
        r.tenantId = t;
        r.caller = as("vic", "Read");
        flows.register(r);
      }));
    auto reg = register(c, "Ada@Example.com", ["terms", "privacy", "newsletter"]);
    auto ada = reg.customer;
    assert(ada.email == "ada@example.com" && ada.status == CustomerStatus.pending && ada.country == "GB");
    assert(reg.verificationRequired && reg.verificationCode.length == 0, "codes go to the customer only");
    assert(ada.passwordHash != password && !ada.passwordHash.canFind(password) && ada.passwordHash.length && ada.verificationHash.length);
    assert(failsWith(CidErrorKind.conflict, () { register(c, "ada@example.com"); }));
    assert(consents.overview(t, ada.id, system).all!(o => o.state == ConsentState.granted));
    // pending customers cannot log in
    assert(failsWith(CidErrorKind.unauthorized, () { login(c, "ada@example.com"); }));
    auto code = outbox(c).lastCode("ada@example.com", "verification");
    assert(code.length >= 32, code);
    assert(failsWith(CidErrorKind.ruleViolation, () {
        flows.verifyEmail(t, "ada@example.com", "00000000", site, browser);
      }));
    ada = flows.verifyEmail(t, "ada@example.com", code, site, browser);
    assert(ada.status == CustomerStatus.active && ada.emailVerified && ada.verificationHash.length == 0);
    assert(failsWith(CidErrorKind.ruleViolation, () { flows.verifyEmail(t, "ada@example.com", code, site, browser); }),
      "a code works once");

    // sessions: the token is returned once, stored as a hash
    auto s1 = login(c, "ADA@example.com");
    assert(s1.token.length >= 40 && s1.session.tokenHash != s1.token && s1.pendingConsents.length == 0);
    assert(s1.session.expiresAt - s1.session.startedAt == 1440L * 60 * 10_000_000, "site policy: one day");
    auto v = flows.validateSession(t, s1.token, site);
    assert(v.customer.id == ada.id && v.token.length == 0);
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, "not-a-token", site); }));
    auto s2 = login(c, "ada@example.com");
    assert(customers.get(t, ada.id, system).loginCount == 2);

    // own consents with the session
    auto nl = flows.decideConsent(t, s2.token, "newsletter", false, site, browser);
    assert(nl.status == ConsentStatus.withdrawn && nl.source == ConsentSource.profile);

    // change the password: the other sessions end
    assert(failsWith(CidErrorKind.unauthorized, () {
        flows.changePassword(t, s2.token, "wrong", "Moonlight-2027", site, browser);
      }));
    flows.changePassword(t, s2.token, password, "Moonlight-2027", site, browser);
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, s1.token, site); }), "other session ended");
    flows.validateSession(t, s2.token, site);
    assert(failsWith(CidErrorKind.unauthorized, () { login(c, "ada@example.com"); }), "old password");

    // reset: no hint for unknown addresses, the code ends every session
    assert(!flows.requestPasswordReset(t, "nobody@example.com", site).sent);
    auto reset = flows.requestPasswordReset(t, "ada@example.com", site);
    assert(reset.sent && reset.code.length == 0 && reset.customerId == ada.id.value);
    auto resetCode = outbox(c).lastCode("ada@example.com", "passwordReset");
    assert(failsWith(CidErrorKind.invalid, () {
        flows.completePasswordReset(t, "ada@example.com", resetCode, "short", site, browser);
      }));
    flows.completePasswordReset(t, "ada@example.com", resetCode, "Starlight-2028", site, browser);
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, s2.token, site); }));
    auto s3 = login(c, "ada@example.com", "Starlight-2028");
    flows.logout(t, s3.token, site, browser);
    flows.logout(t, s3.token, site, browser); // idempotent
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, s3.token, site); }));

    // lockout after the attempts of the site policy (5), for its lockout minutes (15)
    foreach (_; 0 .. 5)
      assert(failsWith(CidErrorKind.unauthorized, () { login(c, "ada@example.com", "wrong"); }));
    assert(failsWith(CidErrorKind.unauthorized, () { login(c, "ada@example.com", "Starlight-2028"); }), "locked");
    assert(customers.get(t, ada.id, system).isTemporarilyLockedAt(clock.now));
    clock.advance(16 * 60);
    auto s4 = login(c, "ada@example.com", "Starlight-2028");
    clock.advance(25 * 3600);
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, s4.token, site); }), "expired");

    // the activity tells the story
    auto actions = events.list(t, system).filter!(e => e.customerId == ada.id).map!(e => e.action).array;
    foreach (a; [CustomerAction.registered, CustomerAction.verified, CustomerAction.loginSucceeded,
        CustomerAction.loginFailed, CustomerAction.locked, CustomerAction.passwordChanged,
        CustomerAction.passwordResetRequested, CustomerAction.passwordReset, CustomerAction.logout,
        CustomerAction.consentGranted, CustomerAction.consentWithdrawn])
      assert(actions.canFind(a), cast(string) a);
    assert(sessions.list(t, system).length == 4);
  }
}

///
unittest {
  auto clock = new ManualClock(nowStdTime());
  customerFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-cid-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  customerFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  customerFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  auto ada = other.ports.customers.list(t, system).filter!(x => x.email == "ada@example.com").array;
  assert(ada.length == 1 && ada[0].emailVerified && ada[0].hasPassword);
  assert(other.ports.consents.list(t, system).length == 3 && other.ports.policies.activePolicy(t).id.value == "default");

  auto mongoUri = () @trusted { return environment.get("CUSTOMER_IDENTITY_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_customer_identity_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    customerFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Social and federated logins: registration, linking by verified e-mail,
/// sealed client secrets, attribute mapping, unlinking and providers in use.
unittest {
  auto c = newContainer();
  setUpStatements(c);
  auto cfg = as("ines", "Configure");
  with (c.ports) {
    auto google = providers.create(createCommand(t, cfg, "google", IdentityProviderInput("Google", "", "google",
        "client-1", "s3cr3t-value", "", "", "https://shop.example.com/cb", ["openid", "email"], [], "active")));
    assert(google.clientSecret.startsWith(sealedPrefix) && google.secretHint == "alue" && !google.clientSecret
        .canFind("s3cr3t"));
    assert(c.cipher.open(providers.get(t, google.id, system).clientSecret) == "s3cr3t-value");
    providers.update(updateCommand(t, cfg, "google", IdentityProviderInput("Google login"), "name"));
    assert(c.cipher.open(providers.get(t, google.id, system).clientSecret) == "s3cr3t-value", "empty keeps the secret");
    assert(failsWith(CidErrorKind.invalid, () {
        providers.create(createCommand(t, cfg, "corp", IdentityProviderInput("Corp", "", "saml")));
      }), "SAML needs the metadata");
    providers.create(createCommand(t, cfg, "corp", IdentityProviderInput("Corp", "", "saml", "", "", "",
        "https://idp.example.com/metadata", "", null, ["department=data.department", "surname=lastName"], "active",
        true, true)));

    SocialLoginRequest r;
    r.tenantId = t;
    r.caller = site;
    r.providerId = "google";
    r.externalId = "g-1";
    r.claims = ["email": "noah@gmail.example", "email_verified": "true", "given_name": "Noah", "name": "Noah F."];
    r.client = browser;
    auto first = flows.socialLogin(r);
    assert(first.registered && !first.linked && first.customer.source == RegistrationSource.social);
    assert(first.customer.firstName == "Noah" && first.customer.emailVerified && !first.customer.hasPassword);
    assert(first.pendingConsents.sort.array == ["privacy", "terms"], first.pendingConsents.to!string);
    auto again = flows.socialLogin(r);
    assert(!again.registered && again.customer.id == first.customer.id);
    assert(identities.list(t, system).length == 1 && identities.list(t, system)[0].logins == 2);
    assert(providers.get(t, google.id, system).logins == 2);

    // a verified customer is linked by e-mail; an unverified one must log in first
    register(c, "ada@example.com");
    r.externalId = "g-2";
    r.claims = ["email": "ada@example.com"];
    assert(failsWith(CidErrorKind.ruleViolation, () { flows.socialLogin(r); }), "Ada is not verified yet");
    auto ada = customers.list(t, system).filter!(x => x.email == "ada@example.com").array[0];
    customers.markVerified(t, ada.id, as("sam", "Support"));
    auto linked = flows.socialLogin(r);
    assert(linked.linked && linked.customer.id == ada.id);

    // federation: mapped attributes, verified by the enterprise
    r.providerId = "corp";
    r.externalId = "EMP-1";
    r.claims = ["email": "tom@corp.example", "surname": "Weber", "department": "Purchasing"];
    auto tom = flows.socialLogin(r).customer;
    assert(tom.source == RegistrationSource.federation && tom.lastName == "Weber" && tom.emailVerified);
    assert(parseJsonString(tom.profileData)["department"].get!string == "Purchasing", tom.profileData);

    // rules: unlinking the only login method, deleting a provider in use, inactive providers
    auto noahIdentity = identities.list(t, system).filter!(i => i.customerId == first.customer.id).array[0];
    assert(failsWith(CidErrorKind.ruleViolation, () {
        identities.remove(t, noahIdentity.id, as("max", "Manage"));
      }), "Noah has no password");
    auto adaIdentity = identities.list(t, system).filter!(i => i.customerId == ada.id).array[0];
    identities.remove(t, adaIdentity.id, as("max", "Manage"));
    assert(failsWith(CidErrorKind.ruleViolation, () { providers.remove(t, google.id, cfg); }));
    providers.update(updateCommand(t, cfg, "google", IdentityProviderInput("", "", "", "", "", "", "", "", null, null,
        "inactive"), "status"));
    r.providerId = "google";
    r.externalId = "g-1";
    assert(failsWith(CidErrorKind.ruleViolation, () { flows.socialLogin(r); }));
    auto notes = notifications.list(t, cfg, "en");
    assert(notes.any!(n => n.kind == "inactiveProvider" && n.targetId == "google"), notes.map!(n => n.kind).array.to!string);
    assert(c.audit.types.canFind("secret.stored") && c.audit.types.canFind("identity.linked"));
  }
}

/// Consent statements: versions make the grants outdated; required consents; records stay.
unittest {
  auto c = newContainer();
  setUpStatements(c);
  auto cfg = as("ines", "Configure");
  auto care = as("sam", "Support");
  with (c.ports) {
    auto ada = register(c, "ada@example.com").customer;
    customers.markVerified(t, ada.id, care);
    auto care2 = consents.decide(ConsentDecision(t, care, ada.id.value, "newsletter", true, ConsentSource.support,
        "phone call"));
    assert(care2.status == ConsentStatus.granted && care2.note == "phone call" && care2.statementVersion == "1.0.0");
    assert(failsWith(CidErrorKind.ruleViolation, () {
        statements.update(updateCommand(t, cfg, "terms", ConsentStatementInput("", "", "", "", "0.9.0"), "version_"));
      }), "no downgrade");
    statements.update(updateCommand(t, cfg, "terms", ConsentStatementInput("", "", "", "", "2.0.0"), "version_"));
    auto overview = consents.overview(t, ada.id, system);
    assert(overview.filter!(o => o.statement.id.value == "terms").array[0].state == ConsentState.outdated);
    auto s = login(c, "ada@example.com");
    assert(s.pendingConsents == ["terms"], s.pendingConsents.to!string);
    auto notes = notifications.list(t, cfg, "de");
    assert(notes.any!(n => n.kind == "outdatedConsents" && n.title == "'Terms' hat eine neue Version 2.0.0"),
      notes.map!(n => n.title).array.to!string);
    flows.decideConsent(t, s.token, "terms", true, site, browser);
    assert(flows.validateSession(t, s.token, site).pendingConsents.length == 0);
    assert(failsWith(CidErrorKind.ruleViolation, () { statements.remove(t, ConsentStatementId("terms"), cfg); }));
    assert(failsWith(CidErrorKind.forbidden, () {
        statements.create(createCommand(t, care, "x", ConsentStatementInput("X")));
      }));
    // an inactive statement cannot be granted
    ConsentStatementInput off;
    off.active = false;
    statements.update(updateCommand(t, cfg, "newsletter", off, "active"));
    assert(failsWith(CidErrorKind.ruleViolation, () {
        consents.decide(ConsentDecision(t, care, ada.id.value, "newsletter", true));
      }));
    assert(c.audit.types.canFind("statement.versioned") && c.audit.types.canFind("consent.granted"));
  }
}

/// Customer care and data protection: lock, unlock, revoke, verify, export, erasure; scopes.
unittest {
  auto c = newContainer();
  setUpStatements(c);
  auto care = as("sam", "Support");
  auto manager = as("max", "Manage");
  with (c.ports) {
    auto ada = register(c, "ada@example.com").customer;
    assert(failsWith(CidErrorKind.forbidden, () { customers.markVerified(t, ada.id, as("vic", "Read")); }));
    customers.markVerified(t, ada.id, care);
    login(c, "ada@example.com");
    login(c, "ada@example.com");
    assert(customers.revokeSessions(t, ada.id, "stolen phone", care) == 2);
    auto s = login(c, "ada@example.com");
    auto locked = customers.lock(t, ada.id, "fraud report", care);
    assert(locked.status == CustomerStatus.locked && locked.lockReason == "fraud report");
    assert(failsWith(CidErrorKind.unauthorized, () { flows.validateSession(t, s.token, site); }), "sessions ended");
    assert(failsWith(CidErrorKind.unauthorized, () { login(c, "ada@example.com"); }));
    assert(notifications.list(t, care, "en").any!(n => n.kind == "lockedCustomer" && n.targetId == ada.id.value));
    customers.unlock(t, ada.id, care);
    assert(failsWith(CidErrorKind.ruleViolation, () { customers.unlock(t, ada.id, care); }));
    login(c, "ada@example.com");
    auto reset = customers.sendPasswordReset(t, ada.id, care);
    assert(reset.sent && outbox(c).lastCode("ada@example.com", "passwordReset").length >= 32);

    // customer care cannot change master data; the customer manager can
    assert(failsWith(CidErrorKind.forbidden, () {
        customers.update(updateCommand(t, care, ada.id.value, CustomerInput("", "Ada"), "firstName"));
      }));
    customers.update(updateCommand(t, manager, ada.id.value, CustomerInput("", "Augusta", "", "+44 20 7946 0000"),
        "firstName", "phone"));
    assert(failsWith(CidErrorKind.invalid, () {
        customers.update(updateCommand(t, manager, ada.id.value, CustomerInput("", "", "", "12ab"), "phone"));
      }));
    auto created = customers.create(createCommand(t, manager, "", CustomerInput("grace@example.com", "Grace",
        "Hopper", "", "en", "US", "1906-12-09")));
    assert(created.status == CustomerStatus.active && created.source == RegistrationSource.admin);
    assert(failsWith(CidErrorKind.ruleViolation, () {
        customers.create(createCommand(t, manager, "", CustomerInput("kid@example.com", "", "", "", "en", "",
          isoDateText(plusDays(nowStdTime(), -365 * 10)))));
      }), "minimum age 16");

    // right of access and erasure
    assert(failsWith(CidErrorKind.forbidden, () { customers.exportData(t, ada.id, care); }));
    auto data = customers.exportData(t, ada.id, manager);
    assert(data["customer"]["email"].get!string == "ada@example.com" && data["consents"].length == 2);
    assert(data["sessions"].length == 4 && data["activity"].length > 5 && !data.toString.canFind("passwordHash"));
    customers.remove(t, ada.id, manager);
    assert(sessions.list(t, system).length == 0 && consents.list(t, system).length == 0);
    assert(events.list(t, system).all!(e => e.customerId != ada.id));
    assert(c.audit.types.canFind("customer.exported") && c.audit.types.canFind("customer.deleted"));
  }
}

/// Screen sets and site policies.
unittest {
  auto c = newContainer();
  auto cfg = as("ines", "Configure");
  with (c.ports) {
    assert(failsWith(CidErrorKind.invalid, () {
        screenSets.create(createCommand(t, cfg, "evil", ScreenSetInput("Evil", "", "login",
          `<form><img src=x onerror="steal()"></form>`)));
      }));
    assert(failsWith(CidErrorKind.invalid, () {
        screenSets.create(createCommand(t, cfg, "evil", ScreenSetInput("Evil", "", "login", `<script>x()</script>`)));
      }));
    auto login = screenSets.create(createCommand(t, cfg, "login", ScreenSetInput("Login", "", "login",
        `<form><input name="email"/></form>`, "", ["en", "de"])));
    assert(login.status == ScreenSetStatus.draft);
    login = screenSets.publish(t, login.id, cfg);
    assert(login.status == ScreenSetStatus.published && login.publishedBy == "ines");
    assert(failsWith(CidErrorKind.forbidden, () { screenSets.publish(t, login.id, as("max", "Manage")); }));

    auto def = policies.activePolicy(t);
    assert(def.id.value == "default" && def.active && def.passwordStrength == PasswordStrength.medium);
    assert(!policies.ensureDefault(t), "idempotent");
    SitePolicyInput strict;
    strict.name = "Strict";
    strict.passwordMinLength = 14;
    strict.passwordStrength = "strong";
    strict.mfaRequired = true;
    assert(failsWith(CidErrorKind.invalid, () { policies.create(createCommand(t, cfg, "strict", strict)); }),
      "MFA needs a method");
    strict.mfaMethod = "totp";
    strict.registrationOpen = false;
    policies.create(createCommand(t, cfg, "strict", strict));
    assert(policies.activePolicy(t).id.value == "default", "a new policy is not active");
    policies.activate(t, SitePolicyId("strict"), cfg);
    assert(policies.activePolicy(t).id.value == "strict" && !policies.get(t, SitePolicyId("default"), system).active);
    assert(failsWith(CidErrorKind.ruleViolation, () { policies.remove(t, SitePolicyId("strict"), cfg); }));
    assert(failsWith(CidErrorKind.ruleViolation, () { register(c, "ada@example.com", []); }), "registration closed");
    policies.remove(t, SitePolicyId("default"), cfg);
  }
}

/// Applications: secrets shown once, client credentials, revocation and expiry.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  auto cfg = as("cfg", "Configure");
  with (c.ports) {
    assert(failsWith(CidErrorKind.forbidden, () {
        accounts.create(createCommand(t, as("m", "Manage"), "shop", AccountInput("Shop", "", ["Authenticate"])));
      }));
    assert(failsWith(CidErrorKind.invalid, () {
        accounts.create(createCommand(t, cfg, "shop", AccountInput("Shop", "", ["Configure"])));
      }), "applications get Read, Authenticate, Support or Manage");
    auto a = accounts.create(createCommand(t, cfg, "shop", AccountInput("Shop", "", ["Authenticate"])));
    assert(a.scopes == ["Read", "Authenticate"] && !a.isUsableAt(clock.now), "no secret yet");
    auto s1 = accounts.rotateSecret(t, a.id, cfg);
    assert(s1.length >= 40 && accounts.get(t, a.id, system).secretHint == s1[$ - 4 .. $]);
    assert(failsWith(CidErrorKind.unauthorized, () { accounts.authenticate(t, "shop", "wrong"); }));
    auto token = accounts.authenticate(t, "shop", s1);
    auto ctx = resolveRequestContext("Bearer " ~ token.accessToken, "", "", "default", c.security.verifier);
    assert(ctx.authenticated && ctx.userId == "shop" && ctx.hasScope("Authenticate") && !ctx.hasScope("Support"));
    auto s2 = accounts.rotateSecret(t, a.id, cfg);
    assert(failsWith(CidErrorKind.unauthorized, () { accounts.authenticate(t, "shop", s1); }), "the old secret stops working");
    accounts.update(updateCommand(t, cfg, "shop", AccountInput("", "", null, "revoked"), "status"));
    assert(failsWith(CidErrorKind.unauthorized, () { accounts.authenticate(t, "shop", s2); }));
    accounts.update(updateCommand(t, cfg, "shop", AccountInput("", "", null, "active", isoDateText(plusDays(clock.now,
        3))), "status", "expiresAt"));
    accounts.authenticate(t, "shop", s2);
    auto notes = notifications.list(t, cfg, "en");
    assert(notes.any!(n => n.kind == "expiringAccount" && n.targetId == "shop"), notes.map!(n => n.kind).array.to!string);
    clock.advance(4 * 86_400);
    assert(failsWith(CidErrorKind.unauthorized, () { accounts.authenticate(t, "shop", s2); }), "expired");
    assert(c.audit.types.canFind("secret.generated") && c.audit.types.canFind("token.issued"));
  }
}

/// Multi tenancy: onboarding, isolation, quotas of the plan, suspension, offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin", "Configure");
  with (c.ports) {
    assert(failsWith(CidErrorKind.forbidden, () {
        tenants.create(createCommand(t, admin, "acme", TenantInput("ACME", "", "free", "active", "boss", "Boss-password-1")));
      }), "provider tenant only");
    tenants.create(createCommand(provider, admin, "acme", TenantInput("ACME", "", "free", "active", "boss",
        "Boss-password-1", "", 2, 1, 0)));
    auto acme = TenantId("acme");
    LoginRequest login;
    login.tenantId = acme;
    login.username = "boss";
    login.password = "Boss-password-1";
    assert(authentication.login(login).scopes.canFind("Admin"));
    assert(tenants.quotaOf(acme).customers == 2 && tenants.quotaOf(acme).identityProviders == 1
        && tenants.quotaOf(acme).applications == 2);
    assert(policies.activePolicy(acme).id.value == "default", "onboarding creates the default site policy");
    // isolation
    auto m = as("boss", "Manage");
    customers.create(createCommand(acme, m, "c1", CustomerInput("one@acme.example")));
    assert(customers.list(t, system).all!(x => x.id.value != "c1"));
    customers.create(createCommand(acme, m, "c2", CustomerInput("two@acme.example")));
    assert(failsWith(CidErrorKind.ruleViolation, () {
        customers.create(createCommand(acme, m, "c3", CustomerInput("three@acme.example")));
      }), "2 customers");
    foreach (i; 0 .. 3)
      customers.create(createCommand(t, m, "x" ~ i.to!string, CustomerInput("x" ~ i.to!string ~ "@t.example")));
    auto cfg = as("boss", "Configure");
    providers.create(createCommand(acme, cfg, "google", IdentityProviderInput("Google", "", "google", "id")));
    assert(failsWith(CidErrorKind.ruleViolation, () {
        providers.create(createCommand(acme, cfg, "apple", IdentityProviderInput("Apple", "", "apple", "id")));
      }));
    auto stats = statistics.compute(acme);
    assert(stats.customerQuota == 2 && stats.customers == 2 && stats.identityProviderQuota == 1, statisticsRow(stats)
        .toString);
    assert(notifications.list(acme, as("boss", "Admin"), "en").any!(n => n.kind == "quota"));
    // suspension and offboarding
    tenants.update(updateCommand(provider, admin, "acme", TenantInput("", "", "", "suspended"), "status"));
    assert(!tenants.isActive(acme));
    assert(failsWith(CidErrorKind.unauthorized, () { authentication.login(login); }));
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(customers.list(acme, system).length == 0 && users.listUsers(acme).length == 0);
  }
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "sam";
  r.password = "support password";
  r.roles = ["SupportAgent"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(CidErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "sam";
  login.password = "support password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Support"], ok.scopes.to!string);
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "sam" && ctx.hasScope("Support"));

  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("sam");
  profile.language = "de";
  profile.displayName = "Sam Support";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Sam Support");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("sam");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new support password";
  assert(failsWith(CidErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "support password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new support password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(CidErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new support password";
  assert(failsWith(CidErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "sam"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("sam"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(CidErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("sam");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(CidErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(CidErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("SupportAgent"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, flows as actions, statistics and German messages.
unittest {
  auto c = newContainer();
  setUpStatements(c);
  c.engine.enforceScopes = true;
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  RequestContext shop = viewer;
  shop.userId = "web-shop";
  shop.scopes = ["Read", "Authenticate"];
  auto registration = parseJsonString(`{"email":"ada@example.com","password":"Sunshine-2026","firstName":"Ada",
    "consents":"terms,privacy","ipAddress":"203.0.113.7","profileData":"{\"shoeSize\":38}"}`);
  assert(status(() { c.engine.invoke(viewer, "RegisterCustomer", registration); }) == 403);
  auto reg = c.engine.invoke(shop, "RegisterCustomer", registration);
  assert(reg["registered"].get!bool && reg["verificationRequired"].get!bool && reg["status"].get!string == "pending");
  assert(reg["code"].type == Json.Type.null_ && reg["token"].type == Json.Type.null_);
  auto id = reg["customerId"].get!string;
  auto code = outbox(c).lastCode("ada@example.com", "verification");
  auto verified = c.engine.invoke(shop, "VerifyEmail", Json(["email": Json("ada@example.com"), "code": Json(code)]));
  assert(verified["emailVerified"].get!bool && verified["password"].type == Json.Type.null_);
  auto session = c.engine.invoke(shop, "LoginCustomer", Json(["email": Json("ada@example.com"),
      "password": Json(password), "device": Json("iPhone")]));
  assert(session["token"].get!string.length >= 40 && session["pendingConsents"].get!string == "");
  auto token = session["token"].get!string;
  auto check = c.engine.invoke(shop, "ValidateSession", Json(["token": Json(token)]));
  assert(check["customerId"].get!string == id && check["token"].type == Json.Type.null_);

  auto customer = c.engine.read(viewer, "Customers", id);
  assert(customer["activeSessions"].get!long == 1 && customer["consentCount"].get!long == 2, customer.toString);
  assert(!customer.toString.canFind("pbkdf2") && customer["hasPassword"].get!bool);
  auto rows = c.engine.query(viewer, "Sessions", ["$filter": "customerId eq '" ~ id ~ "'"]).rows;
  assert(rows.length == 1 && rows[0]["device"].get!string == "iPhone" && !rows[0].toString.canFind("tokenHash"));
  assert(c.engine.query(viewer, "Consents", ["$filter": "state eq 'granted'"]).total == 2);
  assert(c.engine.query(viewer, "CustomerEvents", ["$filter": "action eq 'loginSucceeded'"]).total == 1);
  assert(c.engine.read(viewer, "ConsentStatements", "terms")["granted"].get!long == 1);

  // customer care and data protection
  assert(status(() { c.engine.invoke(viewer, "LockCustomer", Json(["id": Json(id)])); }) == 403);
  RequestContext care = viewer;
  care.userId = "sam";
  care.scopes = ["Read", "Support"];
  auto locked = c.engine.invoke(care, "LockCustomer", Json(["id": Json(id), "reason": Json("fraud")]));
  assert(locked["status"].get!string == "locked" && locked["activeSessions"].get!long == 0);
  assert(status(() { c.engine.invoke(shop, "ValidateSession", Json(["token": Json(token)])); }) == 401);
  c.engine.invoke(care, "UnlockCustomer", Json(["id": Json(id)]));
  auto withdrawn = c.engine.invoke(care, "WithdrawConsent", Json(["customerId": Json(id),
      "statementId": Json("privacy"), "note": Json("by letter")]));
  assert(withdrawn["state"].get!string == "withdrawn" && withdrawn["note"].get!string == "by letter");
  assert(status(() { c.engine.update(care, "Customers", id, Json(["firstName": Json("X")])); }) == 403);
  assert(status(() { c.engine.invoke(care, "ExportCustomer", Json(["id": Json(id)])); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "max";
  manager.scopes = ["Read", "Manage"];
  auto exported = c.engine.invoke(manager, "ExportCustomer", Json(["id": Json(id)]));
  assert(exported["content"].get!string.canFind("ada@example.com"));
  auto changed = c.engine.update(manager, "Customers", id, parseJsonString(`{"segments":["vip","eu"],
    "profileData":{"shoeSize":39}}`));
  assert(changed["segmentsText"].get!string == "vip, eu" && changed["profileData"].get!string.canFind("39"));

  // configuration
  RequestContext cfg = viewer;
  cfg.userId = "ines";
  cfg.scopes = ["Read", "Configure"];
  auto p = c.engine.create(cfg, "IdentityProviders", parseJsonString(`{"id":"google","name":"Google",
    "providerType":"google","clientId":"c-1","clientSecret":"top-secret-1","status":"active",
    "attributeMapping":["given_name=firstName"]}`));
  assert(p["clientSecret"].type == Json.Type.null_ && p["secretHint"].get!string == "…et-1", p.toString);
  assert(status(() { c.engine.create(manager, "IdentityProviders", Json(["id": Json("x"), "name": Json("X")])); }) == 403);
  auto social = c.engine.invoke(shop, "SocialLogin", parseJsonString(`{"providerId":"google","externalId":"g-7",
    "claims":{"email":"noah@gmail.example","email_verified":true,"given_name":"Noah"}}`));
  assert(social["registered"].get!bool && social["pendingConsents"].get!string.canFind("terms"));
  auto acc = c.engine.create(cfg, "ServiceAccounts", parseJsonString(`{"id":"shop","name":"Shop","scopes":["Authenticate"]}`));
  assert(acc["secret"].get!string.length >= 40 && acc["usable"].get!bool && acc["scopesText"].get!string == "Read, Authenticate");
  assert(c.engine.read(cfg, "ServiceAccounts", "shop")["secret"].type == Json.Type.null_, "shown once");
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["customers"].get!long == 2 && stats["activeSessions"].get!long == 1 && stats["applications"].get!long == 1,
    stats.toString);
  assert(stats["socialIdentities"].get!long == 1 && stats["changesLast24h"].get!long > 0, stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.invoke(viewer, "LockCustomer", Json(["id": Json(id)]));
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.msg == "Fehlende Berechtigung (Scope) 'Support'", ex.msg);
  try {
    c.engine.read(viewer, "Customers", "nope");
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 404 && ex.msg == "Kunde 'nope' wurde nicht gefunden", ex.msg);
  try {
    c.engine.invoke(shop, "RegisterCustomer", registration);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 409 && ex.msg == "Ein Kunde mit der E-Mail-Adresse 'ada@example.com' existiert bereits", ex.msg);
}

/// Notifications for customer care and administrators; changes of others; the search.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpStatements(c);
  auto care = as("sam", "Support");
  register(c, "grace@example.com");
  clock.advance(2 * 86_400); // reported after a day
  auto ada = register(c, "ada@example.com").customer;
  c.ports.customers.markVerified(t, ada.id, as("max", "Support"));
  foreach (_; 0 .. 5)
    try
      login(c, "ada@example.com", "wrong");
    catch (CustomerIdentityException) {
    }
  auto notes = c.ports.notifications.list(t, care, "en");
  assert(notes.any!(n => n.kind == "lockedCustomer" && n.priority == NotificationPriority.medium), notes.map!(n => n.kind)
      .array.to!string);
  assert(notes.any!(n => n.kind == "pendingVerification" && n.title == "1 registrations wait for the e-mail verification"),
    notes.map!(n => n.title).array.to!string);
  assert(notes.any!(n => n.kind == "change"), "changes of others");
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedCustomer"), "Support only");
  auto hits = c.ports.search.search(t, "ada@example", 20, as("vic", "Read"));
  assert(hits.length >= 1 && hits[0].type == "customer" && hits[0].id == ada.id.value, hits.map!(h => h.type ~ ":"
      ~ h.id).array.to!string);
  assert(c.ports.search.search(t, "terms", 20, as("vic", "Read")).any!(h => h.type == "statement"));
  assert(c.ports.search.search(t, "admin", 20, as("vic", "Read")).all!(h => h.type != "user"));
  assert(c.ports.search.search(t, "", 20, as("vic", "Read")).length == 0);
}

/// Housekeeping: expired sessions, unverified registrations, retention.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpStatements(c);
  auto ada = register(c, "ada@example.com").customer;
  c.ports.customers.markVerified(t, ada.id, system);
  register(c, "pending@example.com");
  login(c, "ada@example.com");
  clock.advance(2 * 86_400);
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredSessions == 1 && r.removedPendingCustomers == 0, resultJson(r).toString);
  clock.advance(6 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.removedPendingCustomers == 1 && c.ports.customers.list(t, system).length == 1, resultJson(r).toString);
  clock.advance(31 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.purgedSessions == 1 && c.ports.sessions.list(t, system).length == 0, resultJson(r).toString);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.statements == 4 && r.providers == 3 && r.screenSets == 3 && r.customers == 7 && r.identities == 3
      && r.sessions == 6 && r.applications == 2, resultJson(r).toString);
  assert(c.ports.sessions.list(t, system).length == 6 && c.ports.consents.list(t, system).length == r.consents);
  assert(failsWith(CidErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.lockedCustomers == 2 && s.pendingCustomers == 1 && s.socialIdentities == 3 && s.applications == 2,
    statisticsRow(s).toString);
  assert(s.publishedScreenSets == 2 && s.activeIdentityProviders == 2 && s.withdrawnConsents == 1,
    statisticsRow(s).toString);
  auto notes = c.ports.notifications.list(t, Caller.system("sam.support"), "en");
  assert(notes.any!(n => n.kind == "lockedCustomer") && notes.any!(n => n.kind == "outdatedConsents")
      && notes.any!(n => n.kind == "expiringAccount"), notes.map!(n => n.kind).array.to!string);
  auto caps = capabilitiesJson("memory", "jwt", CidPolicy.init);
  assert(caps["providerTypes"].length == 8 && caps["builtInRoles"].length == 5);
}
