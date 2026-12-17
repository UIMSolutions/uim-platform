/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.customer_identity.presentation.odata.engine;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates CustomerIdentityException.
class PortProvider : IEntitySetProvider {
  protected DelegateEntitySetProvider inner;

  this(DelegateEntitySetProvider inner) {
    this.inner = inner;
  }

  Json[] list(const RequestContext ctx) {
    return translated!(Json[])(() => inner.list(ctx));
  }

  Json get(const RequestContext ctx, string key) {
    return translated!Json(() => inner.get(ctx, key));
  }

  Json create(const RequestContext ctx, Json payload) {
    return translated!Json(() => inner.create(ctx, payload));
  }

  Json update(const RequestContext ctx, string key, Json payload) {
    return translated!Json(() => inner.update(ctx, key, payload));
  }

  void remove(const RequestContext ctx, string key) {
    translated!void(() { inner.remove(ctx, key); });
  }
}

/// The OData engine of uim.service with localized errors: the messages of
/// the generic checks (scopes, unknown properties, types) follow the
/// caller's language like the business messages.
class CidODataEngine : ODataEngine {
  this(ODataServiceModel model) {
    super(model);
  }

  override ODataPage query(const RequestContext ctx, string setName, const ODataQuery q) {
    return translated!ODataPage(() => super.query(ctx, setName, q));
  }

  override Json read(const RequestContext ctx, string setName, string key) {
    return translated!Json(() => super.read(ctx, setName, key));
  }

  override Json create(const RequestContext ctx, string setName, Json payload) {
    return translated!Json(() => super.create(ctx, setName, jsonTexts(payload)));
  }

  override Json update(const RequestContext ctx, string setName, string key, Json payload) {
    return translated!Json(() => super.update(ctx, setName, key, jsonTexts(payload)));
  }

  /// The custom profile data of a customer and the claims of a social
  /// login may be sent as JSON objects (REST clients) or as their text (the
  /// UI): the model declares the text.
  static Json jsonTexts(Json payload) @trusted {
    if (payload.type != Json.Type.object)
      return payload;
    Json p = payload;
    foreach (key; ["profileData", "claims"])
      if (key in payload && payload[key].type == Json.Type.object) {
        if (p is payload)
          p = payload.clone;
        p[key] = payload[key].toString;
      }
    return p;
  }

  override void remove(const RequestContext ctx, string setName, string key) {
    translated!void(() { super.remove(ctx, setName, key); });
  }

  override Json invoke(const RequestContext ctx, string actionName, Json parameters) {
    return translated!Json(() => super.invoke(ctx, actionName, jsonTexts(parameters)));
  }
}

ODataEngine customerIdentityEngine(CidPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new CidODataEngine(customerIdentityModel());
  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  /// A provider over a maintained resource port; rows(t, entities) builds
  /// the rows of many entities at once (derived facts once per call).
  PortProvider resourceProvider(TEntity, TId, TInput, R)(IManageResource!(TEntity, TId, TInput) port, R rows) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => rows(tenantOf(ctx), port.list(tenantOf(ctx), caller(ctx)));
    p.onGet = (const RequestContext ctx, string key) => rows(tenantOf(ctx), [
      port.get(tenantOf(ctx), TId(key), caller(ctx))
    ])[0];
    p.onCreate = (const RequestContext ctx, Json payload) => rows(tenantOf(ctx), [
      port.create(createCommandOf!TInput(ctx, engine.enforceScopes, payload))
    ])[0];
    p.onUpdate = (const RequestContext ctx, string key, Json payload) => rows(tenantOf(ctx), [
      port.update(updateCommandOf!TInput(ctx, engine.enforceScopes, key, payload))
    ])[0];
    p.onRemove = (const RequestContext ctx, string key) { port.remove(tenantOf(ctx), TId(key), caller(ctx)); };
    return new PortProvider(p);
  }

  // ── lookups (the system view: facts, not visibility) ────────────────────
  auto system = Caller.system();

  string[string] namesOf(E)(E[] items) {
    string[string] names;
    foreach (x; items)
      names[x.id.value] = x.name;
    return names;
  }

  string[string] emailsOf(TenantId t) {
    string[string] emails;
    foreach (c; ports.customers.list(t, system))
      emails[c.id.value] = c.email;
    return emails;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] customerRows(TenantId t, Customer[] items) {
    auto at = clock.now;
    CustomerFacts[string] facts;
    foreach (c; items)
      facts[c.id.value] = CustomerFacts.init;
    foreach (i; ports.identities.list(t, system))
      if (auto f = i.customerId.value in facts)
        f.identities++;
    foreach (x; ports.sessions.list(t, system))
      if (auto f = x.customerId.value in facts)
        if (x.isActiveAt(at))
          f.activeSessions++;
    foreach (r; ports.consents.list(t, system))
      if (auto f = r.customerId.value in facts)
        if (r.status == ConsentStatus.granted)
          f.consents++;
    return items.map!(c => customerRow(c, facts[c.id.value], at)).array;
  }

  Json[] sessionRows(TenantId t, CustomerSession[] items) {
    auto emails = emailsOf(t);
    auto at = clock.now;
    return items.map!(x => sessionRow(x, emails.get(x.customerId.value, ""), at)).array;
  }

  Json[] identityRows(TenantId t, SocialIdentity[] items) {
    auto emails = emailsOf(t);
    auto providers = namesOf(ports.providers.list(t, system));
    return items.map!(i => identityRow(i, emails.get(i.customerId.value, ""), providers.get(i.providerId, ""))).array;
  }

  Json[] consentRows(TenantId t, ConsentRecord[] items) {
    auto emails = emailsOf(t);
    ConsentStatement[string] statements;
    foreach (st; ports.statements.list(t, system))
      statements[st.id.value] = st;
    auto at = clock.now;
    return items.map!(r => consentRow(r, emails.get(r.customerId.value, ""), statements.get(r.statementId,
        ConsentStatement.init), at)).array;
  }

  Json[] eventRows(TenantId t, CustomerEvent[] items) {
    auto emails = emailsOf(t);
    return items.map!(e => customerEventRow(e, emails.get(e.customerId.value, ""))).array;
  }

  Json[] statementRows(TenantId t, ConsentStatement[] items) {
    StatementFacts[string] facts;
    ConsentStatement[string] byId;
    foreach (st; items) {
      facts[st.id.value] = StatementFacts.init;
      byId[st.id.value] = st;
    }
    auto at = clock.now;
    foreach (r; ports.consents.list(t, system))
      if (auto f = r.statementId in facts)
        final switch (consentStateOf(byId[r.statementId], r, at)) {
        case ConsentState.granted:
          f.granted++;
          break;
        case ConsentState.outdated:
        case ConsentState.expired:
          f.outdated++;
          break;
        case ConsentState.withdrawn:
          f.withdrawn++;
          break;
        case ConsentState.missing:
          break;
        }
    return items.map!(st => statementRow(st, facts[st.id.value])).array;
  }

  Json[] providerRows(TenantId t, IdentityProvider[] items) {
    long[string] linked;
    foreach (i; ports.identities.list(t, system))
      linked[i.providerId]++;
    return items.map!(p => providerRow(p, linked.get(p.id.value, 0))).array;
  }

  Json[] screenSetRows(TenantId t, ScreenSet[] items) {
    return items.map!(x => screenSetRow(x)).array;
  }

  Json[] policyRows(TenantId t, SitePolicy[] items) {
    return items.map!(x => policyRow(x)).array;
  }

  Json[] accountRows(TenantId t, ServiceAccount[] items) {
    auto at = clock.now;
    return items.map!(a => accountRow(a, at)).array;
  }

  Json[] tenantRows(TenantId t, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.customers.list(tenant, system).length,
        ports.providers.list(tenant, system).length, ports.users.listUsers(tenant).length));
    }).array;
  }

  Json[] roleRows(TenantId t, Role[] items) {
    long[string] users;
    foreach (u; ports.users.listUsers(t))
      foreach (r; u.roles)
        users[r]++;
    return items.map!(r => roleRow(r, users.get(r.id.value, 0))).array;
  }

  Json userRowOf(TenantId t, UserAccount u) {
    return userRow(u, ports.users.scopesOf(t, u), clock.now);
  }

  // ── entity sets ─────────────────────────────────────────────────────────
  engine.provide("Customers", resourceProvider(
      cast(IManageResource!(Customer, CustomerId, CustomerInput)) ports.customers, &customerRows));
  engine.provide("Identities", resourceProvider(
      cast(IManageResource!(SocialIdentity, SocialIdentityId, IdentityLinkInput)) ports.identities, &identityRows));
  engine.provide("ConsentStatements", resourceProvider(
      cast(IManageResource!(ConsentStatement, ConsentStatementId, ConsentStatementInput)) ports.statements,
      &statementRows));
  engine.provide("IdentityProviders", resourceProvider(
      cast(IManageResource!(IdentityProvider, IdentityProviderId, IdentityProviderInput)) ports.providers,
      &providerRows));
  engine.provide("ScreenSets", resourceProvider(
      cast(IManageResource!(ScreenSet, ScreenSetId, ScreenSetInput)) ports.screenSets, &screenSetRows));
  engine.provide("SitePolicies", resourceProvider(
      cast(IManageResource!(SitePolicy, SitePolicyId, SitePolicyInput)) ports.policies, &policyRows));
  // service accounts: the secret is created with the account and shown once
  auto accounts = new DelegateEntitySetProvider;
  accounts.onList = (const RequestContext ctx) => accountRows(tenantOf(ctx), ports.accounts.list(tenantOf(ctx),
      caller(ctx)));
  accounts.onGet = (const RequestContext ctx, string key) => accountRows(tenantOf(ctx), [
    ports.accounts.get(tenantOf(ctx), ServiceAccountId(key), caller(ctx))
  ])[0];
  accounts.onCreate = (const RequestContext ctx, Json payload) {
    auto t = tenantOf(ctx);
    auto a = ports.accounts.create(createCommandOf!AccountInput(ctx, engine.enforceScopes, payload));
    auto secret = ports.accounts.rotateSecret(t, a.id, caller(ctx));
    return accountRow(ports.accounts.get(t, a.id, caller(ctx)), clock.now, secret);
  };
  accounts.onUpdate = (const RequestContext ctx, string key, Json payload) => accountRows(tenantOf(ctx), [
    ports.accounts.update(updateCommandOf!AccountInput(ctx, engine.enforceScopes, key, payload))
  ])[0];
  accounts.onRemove = (const RequestContext ctx, string key) {
    ports.accounts.remove(tenantOf(ctx), ServiceAccountId(key), caller(ctx));
  };
  engine.provide("ServiceAccounts", new PortProvider(accounts));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  /// A read-only provider over list/get of a port.
  PortProvider readProvider(TEntity, TId, P, R)(P port, R rows) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => rows(tenantOf(ctx), port.list(tenantOf(ctx), caller(ctx)));
    p.onGet = (const RequestContext ctx, string key) => rows(tenantOf(ctx), [
      port.get(tenantOf(ctx), TId(key), caller(ctx))
    ])[0];
    return new PortProvider(p);
  }

  engine.provide("Sessions", readProvider!(CustomerSession, CustomerSessionId)(ports.sessions, &sessionRows));
  engine.provide("Consents", readProvider!(ConsentRecord, ConsentRecordId)(ports.consents, &consentRows));
  engine.provide("CustomerEvents", readProvider!(CustomerEvent, CustomerEventId)(ports.events, &eventRows));

  auto users = new DelegateEntitySetProvider;
  users.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    return ports.users.listUsers(t).map!(u => userRowOf(t, u)).array;
  };
  users.onGet = (const RequestContext ctx, string key) => userRowOf(tenantOf(ctx), ports.users.getUser(tenantOf(ctx),
      UserAccountId(key)));
  users.onCreate = (const RequestContext ctx, Json p) => userRowOf(tenantOf(ctx), ports.users.createUser(
      createUserRequest(ctx, p)));
  users.onUpdate = (const RequestContext ctx, string key, Json p) => userRowOf(tenantOf(ctx),
    ports.users.updateUser(updateUserRequest(ctx, key, p)));
  users.onRemove = (const RequestContext ctx, string key) {
    ports.users.deleteUser(tenantOf(ctx), UserAccountId(key), actorOf(ctx));
  };
  engine.provide("Users", new PortProvider(users));

  auto logs = new DelegateEntitySetProvider;
  logs.onList = (const RequestContext ctx) => ports.auditLog.list(tenantOf(ctx)).map!(e => logEntryRow(e)).array;
  logs.onGet = (const RequestContext ctx, string key) => logEntryRow(ports.auditLog.get(tenantOf(ctx), LogEntryId(key)));
  engine.provide("LogEntries", new PortProvider(logs));

  auto statistics = new DelegateEntitySetProvider;
  statistics.keyProperty = "tenantId";
  statistics.onGet = (const RequestContext ctx, string key) => statisticsRow(ports.statistics.compute(tenantOf(ctx)));
  engine.provide("Statistics", new PortProvider(statistics));

  // ── actions ─────────────────────────────────────────────────────────────
  void action(string name, Json delegate(const RequestContext, Json) @safe handler) {
    engine.handle(name, (const RequestContext ctx, Json p) => translated!Json(() => handler(ctx, p)));
  }

  Json one(R, E)(R rows, const RequestContext ctx, E e) {
    return rows(tenantOf(ctx), [e])[0];
  }

  Json flowJson(const SessionResult r) {
    auto j = Json.emptyObject;
    j["customerId"] = r.customer.id.value;
    j["email"] = r.customer.email;
    j["status"] = cast(string) r.customer.status;
    j["sessionId"] = textOrNull(r.session.id.value);
    j["token"] = textOrNull(r.token);
    j["expiresAt"] = isoTime(r.session.expiresAt);
    j["pendingConsents"] = r.pendingConsents.join(",");
    j["registered"] = r.registered;
    j["linked"] = r.linked;
    j["verificationRequired"] = false;
    j["code"] = Json(null);
    return j;
  }

  Json codeJson(const CodeResult r) {
    return Json([
      "customerId": textOrNull(r.customerId), "sent": Json(r.sent), "code": textOrNull(r.code),
      "expiresAt": isoTime(r.expiresAt)
    ]);
  }

  // customer flows
  action("RegisterCustomer", (ctx, p) {
    RegistrationRequest r;
    r.tenantId = tenantOf(ctx);
    r.caller = caller(ctx);
    r.email = textOf(p, "email");
    r.password = textOf(p, "password");
    r.firstName = textOf(p, "firstName");
    r.lastName = textOf(p, "lastName");
    r.phone = textOf(p, "phone");
    r.locale = textOf(p, "locale");
    r.country = textOf(p, "country");
    r.birthDate = textOf(p, "birthDate");
    r.profileData = textOrJsonOf(p, "profileData");
    r.consents = listOf(p, "consents");
    r.client = clientOf(p);
    auto result = ports.flows.register(r);
    auto j = flowJson(SessionResult(result.customer));
    j["registered"] = true;
    j["verificationRequired"] = result.verificationRequired;
    j["code"] = textOrNull(result.verificationCode);
    return j;
  });
  action("VerifyEmail", (ctx, p) => one(&customerRows, ctx, ports.flows.verifyEmail(tenantOf(ctx), idParam(p,
      "email"), idParam(p, "code"), caller(ctx), clientOf(p))));
  action("SendVerification", (ctx, p) => codeJson(ports.flows.sendVerification(tenantOf(ctx), idParam(p, "email"),
      caller(ctx))));
  action("LoginCustomer", (ctx, p) {
    CustomerLoginRequest r;
    r.tenantId = tenantOf(ctx);
    r.caller = caller(ctx);
    r.email = textOf(p, "email");
    r.password = textOf(p, "password");
    r.client = clientOf(p);
    return flowJson(ports.flows.login(r));
  });
  action("SocialLogin", (ctx, p) {
    SocialLoginRequest r;
    r.tenantId = tenantOf(ctx);
    r.caller = caller(ctx);
    r.providerId = idParam(p, "providerId");
    r.externalId = idParam(p, "externalId");
    r.claims = claimsOf(p, "claims");
    r.client = clientOf(p);
    return flowJson(ports.flows.socialLogin(r));
  });
  action("ValidateSession", (ctx, p) {
    auto j = flowJson(ports.flows.validateSession(tenantOf(ctx), idParam(p, "token"), caller(ctx)));
    j["token"] = Json(null); // the caller has it
    return j;
  });
  action("LogoutCustomer", (ctx, p) {
    ports.flows.logout(tenantOf(ctx), idParam(p, "token"), caller(ctx), clientOf(p));
    return Json(["count": Json(1)]);
  });
  action("RequestPasswordReset", (ctx, p) => codeJson(ports.flows.requestPasswordReset(tenantOf(ctx), idParam(p,
      "email"), caller(ctx))));
  action("CompletePasswordReset", (ctx, p) => one(&customerRows, ctx, ports.flows.completePasswordReset(tenantOf(ctx),
      idParam(p, "email"), idParam(p, "code"), textOf(p, "newPassword"), caller(ctx), clientOf(p))));
  action("ChangeCustomerPassword", (ctx, p) => one(&customerRows, ctx, ports.flows.changePassword(tenantOf(ctx),
      idParam(p, "token"), textOf(p, "currentPassword"), textOf(p, "newPassword"), caller(ctx), clientOf(p))));
  action("DecideOwnConsent", (ctx, p) => one(&consentRows, ctx, ports.flows.decideConsent(tenantOf(ctx),
      idParam(p, "token"), idParam(p, "statementId"), boolOf(p, "grant", true), caller(ctx), clientOf(p))));

  // customer care and data protection
  action("LockCustomer", (ctx, p) => one(&customerRows, ctx, ports.customers.lock(tenantOf(ctx),
      CustomerId(idParam(p)), textOf(p, "reason"), caller(ctx))));
  action("UnlockCustomer", (ctx, p) => one(&customerRows, ctx, ports.customers.unlock(tenantOf(ctx),
      CustomerId(idParam(p)), caller(ctx))));
  action("VerifyCustomer", (ctx, p) => one(&customerRows, ctx, ports.customers.markVerified(tenantOf(ctx),
      CustomerId(idParam(p)), caller(ctx))));
  action("SendPasswordReset", (ctx, p) => codeJson(ports.customers.sendPasswordReset(tenantOf(ctx),
      CustomerId(idParam(p)), caller(ctx))));
  action("RevokeCustomerSessions", (ctx, p) => Json(["count": Json(ports.customers.revokeSessions(tenantOf(ctx),
      CustomerId(idParam(p)), textOf(p, "reason"), caller(ctx)))]));
  action("RevokeSession", (ctx, p) => one(&sessionRows, ctx, ports.sessions.revoke(tenantOf(ctx),
      CustomerSessionId(idParam(p)), textOf(p, "reason"), caller(ctx))));
  Json decide(const RequestContext ctx, Json p, bool grant) {
    return one(&consentRows, ctx, ports.consents.decide(ConsentDecision(tenantOf(ctx), caller(ctx),
        idParam(p, "customerId"), idParam(p, "statementId"), grant, ConsentSource.support, textOf(p, "note"))));
  }

  action("GrantConsent", (ctx, p) => decide(ctx, p, true));
  action("WithdrawConsent", (ctx, p) => decide(ctx, p, false));
  action("ExportCustomer", (ctx, p) => Json(["content": Json(ports.customers.exportData(tenantOf(ctx),
      CustomerId(idParam(p)), caller(ctx)).toPrettyString)]));

  // configuration
  action("PublishScreenSet", (ctx, p) => one(&screenSetRows, ctx, ports.screenSets.publish(tenantOf(ctx),
      ScreenSetId(idParam(p)), caller(ctx))));
  action("ActivatePolicy", (ctx, p) => one(&policyRows, ctx, ports.policies.activate(tenantOf(ctx),
      SitePolicyId(idParam(p)), caller(ctx))));
  action("RotateSecret", (ctx, p) {
    auto t = tenantOf(ctx);
    auto id = ServiceAccountId(idParam(p));
    auto secret = ports.accounts.rotateSecret(t, id, caller(ctx));
    return accountRow(ports.accounts.get(t, id, caller(ctx)), clock.now, secret);
  });
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
