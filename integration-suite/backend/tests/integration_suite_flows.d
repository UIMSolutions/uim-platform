/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: integration packages,
/// flows and mappings (deploy, send, message monitor, retry, cancel), API
/// proxies and products along their lifecycle, the event mesh (publish,
/// dead message queues, purge), trading partners, webhooks, service
/// accounts with client credentials, the tenant registry with quotas, the
/// built-in login, the OData engine with scope enforcement, German
/// messages, notifications, the central search, demo content and every
/// storage backend (MongoDB only with INTEGRATION_SUITE_TEST_MONGO_URI).
module integration_suite_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.integration_suite;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private IsuContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new IsuContainer(loadIsuConfig(o, "/nonexistent"), storage,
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

private MessageLog send(IsuContainer c, Caller who, string flow, string payload, string correlation = "",
  TenantId tenant = TenantId("t")) {
  SendMessageCommand x;
  x.tenantId = tenant;
  x.caller = who;
  x.flowId = flow;
  x.payload = payload;
  x.correlationId = correlation;
  return c.ports.flows.send(x);
}

private PublishResult publish(IsuContainer c, Caller who, string topic, string payload = "{}") {
  PublishEventCommand x;
  x.tenantId = t;
  x.caller = who;
  x.topic = topic;
  x.payload = payload;
  return c.ports.queues.publish(x);
}

/// A package with a JSON mapping and a flow using it (not deployed).
private void createContent(IsuContainer c, Caller dev, TenantId tenant = TenantId("t")) {
  with (c.ports) {
    packages.create(createCommand(tenant, dev, "o2c", PackageInput("Order to Cash", "Orders", "", "1.0.0", "UIM",
        "Sales", ["sales"], "released")));
    mappings.create(createCommand(tenant, dev, "order-map", MappingInput("o2c", "Order mapping", "", "1.0.0", "active",
        "JSON", "IDoc", "Order", "ORDERS05", "BELNR = orderNumber")));
    flows.create(createCommand(tenant, dev, "orders", FlowInput("o2c", "Replicate orders", "", "1.0.0", "inbound",
        "rest", "/orders", "idoc", "https://erp.example.com/idoc", "order-map", ["Message Mapping"], 30)));
  }
}

/// Content → deploy → messages → retry and cancel, on any storage.
private void integrationFlow(IsuContainer c, ManualClock clock) {
  auto dev = as("dev", "Develop");
  auto ops = as("ops", "Operate");
  auto vic = as("vic", "Read");
  with (c.ports) {
    assert(failsWith(IsuErrorKind.forbidden, () { createContent(c, ops); }), "Operate cannot develop");
    createContent(c, dev);
    assert(failsWith(IsuErrorKind.ruleViolation, () { send(c, ops, "orders", `{"orderNumber": "1"}`); }),
      "not started");
    assert(failsWith(IsuErrorKind.forbidden, () { flows.deploy(t, IntegrationFlowId("orders"), vic); }));
    auto f = flows.deploy(t, IntegrationFlowId("orders"), ops);
    assert(f.runtimeStatus == RuntimeStatus.started && f.deployedVersion == "1.0.0" && f.deployedBy == "ops");

    auto ok = send(c, ops, "orders", `{"orderNumber": "4711"}`, "4711");
    assert(ok.status == MessageStatus.completed && ok.flowVersion == "1.0.0" && ok.payload.length == 0);
    auto bad = send(c, ops, "orders", "<order/>", "4712");
    assert(bad.status == MessageStatus.failed && bad.error.canFind("JSON") && bad.payload == "<order/>", bad.error);
    auto timeout = send(c, ops, "orders", `{"note": "simulate-timeout"}`, "4713");
    assert(timeout.status == MessageStatus.failed && timeout.durationMs == 30_000);

    // retry: the timeout is transient, the wrong format is not
    auto retry = messages.retry(t, timeout.id, ops);
    assert(retry.status == MessageStatus.completed && retry.retryOf == timeout.id.value && retry.attempt == 2
        && retry.correlationId == "4713" && retry.channel == "retry");
    auto old = messages.get(t, timeout.id, vic);
    assert(old.status == MessageStatus.retried && old.retriedBy == retry.id.value && old.payload.length == 0);
    assert(failsWith(IsuErrorKind.ruleViolation, () { messages.retry(t, timeout.id, ops); }), "only failed ones");
    auto again = messages.retry(t, bad.id, ops);
    assert(again.status == MessageStatus.failed && again.attempt == 2);
    messages.cancel(t, again.id, ops);
    assert(messages.get(t, again.id, vic).status == MessageStatus.cancelled);
    assert(messages.list(t, vic).length == 5 && messages.list(t, vic)[0].id == again.id, "newest first");
    assert(failsWith(IsuErrorKind.forbidden, () { messages.remove(t, ok.id, ops); }), "Configure deletes");

    // a newer design time version: undeployed changes until the next deployment
    FlowInput v;
    v.version_ = "1.0.1";
    flows.update(updateCommand(t, dev, "orders", v, "version_"));
    assert(flows.get(t, IntegrationFlowId("orders"), vic).hasUndeployedChanges);
    assert(notifications.list(t, dev, "en").any!(n => n.kind == "undeployedChanges"));
    flows.deploy(t, IntegrationFlowId("orders"), ops);
    assert(!flows.get(t, IntegrationFlowId("orders"), vic).hasUndeployedChanges);

    // references and cascades
    assert(failsWith(IsuErrorKind.ruleViolation, () { mappings.remove(t, MessageMappingId("order-map"), dev); }));
    assert(failsWith(IsuErrorKind.ruleViolation, () { flows.remove(t, IntegrationFlowId("orders"), dev); }), "deployed");
    assert(failsWith(IsuErrorKind.ruleViolation, () { packages.remove(t, IntegrationPackageId("o2c"), dev); }));
    assert(failsWith(IsuErrorKind.invalid, () {
        flows.update(updateCommand(t, dev, "orders", FlowInput("other"), "packageId"));
      }), "packageId is immutable");
    flows.undeploy(t, IntegrationFlowId("orders"), ops);
    assert(failsWith(IsuErrorKind.ruleViolation, () { flows.undeploy(t, IntegrationFlowId("orders"), ops); }));
    packages.remove(t, IntegrationPackageId("o2c"), dev);
    assert(flows.list(t, vic).length == 0 && mappings.list(t, vic).length == 0, "cascade");
    assert(messages.list(t, vic).length == 5, "the message history stays");
    assert(c.audit.types.canFind("flow.deployed") && c.audit.types.canFind("message.failed")
        && c.audit.types.canFind("message.cancelled"));
  }
}

unittest {
  auto clock = new ManualClock(nowStdTime());
  integrationFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-isu-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  integrationFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  integrationFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  auto all = other.ports.messages.list(t, system);
  assert(all.length == 5, all.length.to!string);
  assert(all.count!(m => m.status == MessageStatus.retried) == 2 && all.count!(m => m.status == MessageStatus.cancelled) == 1);
  assert(other.ports.roles.list(t, system).length == 5, "bootstrap is idempotent");

  auto mongoUri = () @trusted { return environment.get("INTEGRATION_SUITE_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_integration_suite_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    integrationFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Deployment failures, the API lifecycle, the event mesh, partners and housekeeping.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  auto dev = as("dev", "Develop");
  auto ops = as("ops", "Operate");
  auto cfg = as("cfg", "Configure");
  with (c.ports) {
    createContent(c, dev);
    // a draft mapping: the runtime refuses the deployment
    MappingInput draft;
    draft.status = "draft";
    mappings.update(updateCommand(t, dev, "order-map", draft, "status"));
    auto f = flows.deploy(t, IntegrationFlowId("orders"), ops);
    assert(f.runtimeStatus == RuntimeStatus.error_ && f.deploymentError.canFind("not active"), f.deploymentError);
    assert(notifications.list(t, ops, "en").any!(n => n.kind == "failedDeployment" && n.targetId == "orders"));
    // blockers: no receiver, deprecated package
    flows.create(createCommand(t, dev, "half", FlowInput("o2c", "Half", "", "1.0.0", "outbound", "http", "/half")));
    assert(failsWith(IsuErrorKind.ruleViolation, () { flows.deploy(t, IntegrationFlowId("half"), ops); }));
    assert(failsWith(IsuErrorKind.conflict, () {
        flows.create(createCommand(t, dev, "dup", FlowInput("o2c", "HALF")));
      }), "unique names");
    assert(failsWith(IsuErrorKind.notFound, () {
        flows.create(createCommand(t, dev, "x", FlowInput("nope", "X")));
      }), "package must exist");

    // API proxies: unique base paths, lifecycle, products need live proxies
    auto api = ApiProxyInput("Orders", "Orders API", "", "1.0.0", "orders/v1", "https://erp.example.com/orders",
      ["verifyApiKey", "quota"]);
    auto a = apiProxies.create(createCommand(t, dev, "orders-api", api));
    assert(a.basePath == "/orders/v1" && a.status == ApiStatus.draft);
    api.name = "Orders 2";
    assert(failsWith(IsuErrorKind.conflict, () { apiProxies.create(createCommand(t, dev, "orders-api-2", api)); }));
    api.policies = ["magic"];
    api.basePath = "/other";
    assert(failsWith(IsuErrorKind.invalid, () { apiProxies.create(createCommand(t, dev, "bad", api)); }));
    auto product = ApiProductInput("Sales", "", "", ["orders-api"], ["sandbox"], [], 60, true, "published");
    assert(failsWith(IsuErrorKind.ruleViolation, () { apiProducts.create(createCommand(t, dev, "sales", product)); }),
      "the proxy is a draft");
    ApiProxyInput status;
    status.status = "published";
    a = apiProxies.update(updateCommand(t, dev, "orders-api", status, "status"));
    assert(a.publishedAt > 0 && a.isLive);
    apiProducts.create(createCommand(t, dev, "sales", product));
    status.status = "draft";
    assert(failsWith(IsuErrorKind.ruleViolation, () {
        apiProxies.update(updateCommand(t, dev, "orders-api", status, "status"));
      }), "published → draft");
    assert(failsWith(IsuErrorKind.ruleViolation, () { apiProxies.remove(t, ApiProxyId("orders-api"), dev); }), "live");
    status.status = "deprecated";
    apiProxies.update(updateCommand(t, dev, "orders-api", status, "status"));
    status.status = "retired";
    apiProxies.update(updateCommand(t, dev, "orders-api", status, "status"));
    assert(failsWith(IsuErrorKind.ruleViolation, () { apiProxies.remove(t, ApiProxyId("orders-api"), dev); }),
      "part of a product");
    apiProducts.remove(t, ApiProductId("sales"), dev);
    apiProxies.remove(t, ApiProxyId("orders-api"), dev);

    // event mesh: matching, capacity, dead message queue, suspended queues, purge
    queues.create(createCommand(t, dev, "dmq", QueueInput("dmq", "", "active", 1)));
    queues.create(createCommand(t, dev, "small", QueueInput("small", "", "active", 2, 1024, 168, "dmq")));
    queues.create(createCommand(t, dev, "paused", QueueInput("paused", "", "suspended")));
    subscriptions.create(createCommand(t, dev, "all-sales", SubscriptionInput("small", "All sales", "sales/>")));
    subscriptions.create(createCommand(t, dev, "created", SubscriptionInput("paused", "Created", "sales/order/created/*")));
    assert(failsWith(IsuErrorKind.invalid, () {
        subscriptions.create(createCommand(t, dev, "bad", SubscriptionInput("small", "Bad", "sales/>/x")));
      }));
    assert(failsWith(IsuErrorKind.invalid, () { publish(c, ops, "sales/*"); }), "no wildcards in topics");
    auto r = publish(c, ops, "sales/order/created/v1");
    assert(r.subscriptions == 2 && r.enqueued == 1 && r.discarded == 1 && r.queues == "small", resultJson(r).toString);
    publish(c, ops, "sales/order/changed/v1");
    r = publish(c, ops, "sales/order/changed/v1");
    assert(r.deadLettered == 1 && r.enqueued == 0, resultJson(r).toString);
    r = publish(c, ops, "sales/order/changed/v1");
    assert(r.discarded == 1, "the dead message queue is full too");
    assert(publish(c, ops, "hr/employee/hired").subscriptions == 0);
    auto small = queues.get(t, MessageQueueId("small"), ops);
    assert(small.isFull && small.messageCount == 2 && subscriptions.get(t, TopicSubscriptionId("all-sales"), ops).matchedTotal == 4);
    assert(notifications.list(t, ops, "en").any!(n => n.kind == "fullQueue" && n.targetId == "small"));
    assert(c.audit.types.canFind("queue.full"));
    assert(failsWith(IsuErrorKind.ruleViolation, () { queues.remove(t, MessageQueueId("dmq"), dev); }));
    assert(queues.purge(t, MessageQueueId("small"), ops).messageCount == 0);
    queues.remove(t, MessageQueueId("small"), dev);
    assert(subscriptions.list(t, ops).length == 1, "cascade");

    // trading partners
    partners.create(createCommand(t, dev, "acme", PartnerInput("ACME", "", "customer", "edifact", "4012345000009", "GLN",
        "de", "", "edi@acme.example.com", ["ORDERS"])));
    assert(partners.get(t, TradingPartnerId("acme"), ops).country == "DE");
    assert(failsWith(IsuErrorKind.invalid, () {
        partners.create(createCommand(t, dev, "x", PartnerInput("X", "", "alien")));
      }));

    // housekeeping: message logs and queue events beyond their retention
    MappingInput active;
    active.status = "active";
    mappings.update(updateCommand(t, dev, "order-map", active, "status"));
    flows.deploy(t, IntegrationFlowId("orders"), ops);
    send(c, ops, "orders", `{"orderNumber": "1"}`);
    publish(c, ops, "sales/order/created/v1"); // only the suspended queue matches
    queues.update(updateCommand(t, dev, "paused", QueueInput("", "", "active"), "status"));
    publish(c, ops, "sales/order/created/v1");
    clock.advance(31 * 86_400);
    auto h = housekeeping.run(t, UserId("cfg"));
    assert(h.purgedMessages == 1 && h.expiredEvents == 2 && h.logEntries > 0, resultJson(h).toString);
    assert(failsWith(IsuErrorKind.forbidden, () { webhooks.list(t, as("anon")); }));
  }
}

/// Service accounts: secrets shown once, client credentials, revocation and expiry.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  auto cfg = as("cfg", "Configure");
  with (c.ports) {
    assert(failsWith(IsuErrorKind.forbidden, () {
        accounts.create(createCommand(t, as("d", "Develop"), "gw", AccountInput("GW", "", ["Operate"])));
      }));
    assert(failsWith(IsuErrorKind.invalid, () {
        accounts.create(createCommand(t, cfg, "gw", AccountInput("GW", "", ["Admin"])));
      }), "never Admin");
    auto a = accounts.create(createCommand(t, cfg, "gw", AccountInput("GW", "", ["Operate"])));
    assert(a.scopes == ["Read", "Operate"] && !a.isUsableAt(clock.now), "no secret yet");
    auto s1 = accounts.rotateSecret(t, a.id, cfg);
    assert(s1.length >= 40 && accounts.get(t, a.id, system).secretHint == s1[$ - 4 .. $]);
    assert(failsWith(IsuErrorKind.unauthorized, () { accounts.authenticate(t, "gw", "wrong"); }));
    auto token = accounts.authenticate(t, "gw", s1);
    auto ctx = resolveRequestContext("Bearer " ~ token.accessToken, "", "", "default", c.security.verifier);
    assert(ctx.authenticated && ctx.userId == "gw" && ctx.hasScope("Operate") && !ctx.hasScope("Develop"));
    auto s2 = accounts.rotateSecret(t, a.id, cfg);
    assert(failsWith(IsuErrorKind.unauthorized, () { accounts.authenticate(t, "gw", s1); }), "the old secret stops working");
    accounts.update(updateCommand(t, cfg, "gw", AccountInput("", "", null, "revoked"), "status"));
    assert(failsWith(IsuErrorKind.unauthorized, () { accounts.authenticate(t, "gw", s2); }));
    accounts.update(updateCommand(t, cfg, "gw", AccountInput("", "", null, "active", isoDateText(plusDays(clock.now, 3))),
        "status", "expiresAt"));
    accounts.authenticate(t, "gw", s2);
    auto notes = notifications.list(t, cfg, "en");
    assert(notes.any!(n => n.kind == "expiringAccount" && n.targetId == "gw"), notes.map!(n => n.kind).array.to!string);
    clock.advance(4 * 86_400);
    assert(failsWith(IsuErrorKind.unauthorized, () { accounts.authenticate(t, "gw", s2); }), "expired");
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
    assert(failsWith(IsuErrorKind.forbidden, () {
        tenants.create(createCommand(t, admin, "acme", TenantInput("ACME", "", "free", "active", "boss", "boss password 1")));
      }), "provider tenant only");
    tenants.create(createCommand(provider, admin, "acme", TenantInput("ACME", "", "free", "active", "boss",
        "boss password 1", "", 2, 3, 0)));
    auto acme = TenantId("acme");
    LoginRequest login;
    login.tenantId = acme;
    login.username = "boss";
    login.password = "boss password 1";
    assert(authentication.login(login).scopes.canFind("Admin"));
    assert(roles.list(acme, system).length == 5, "onboarding creates the built-in roles");
    auto quota = tenants.quotaOf(acme);
    assert(quota.flows == 2 && quota.messagesPerDay == 3 && quota.apiProxies == 5, quota.to!string);
    // isolation
    createContent(c, admin, acme);
    assert(flows.list(t, system).length == 0 && flows.list(acme, system).length == 1);
    // quotas: flows, messages per day, API proxies
    flows.create(createCommand(acme, admin, "second", FlowInput("o2c", "Second")));
    assert(failsWith(IsuErrorKind.ruleViolation, () {
        flows.create(createCommand(acme, admin, "third", FlowInput("o2c", "Third")));
      }), "2 flows on this plan");
    flows.deploy(acme, IntegrationFlowId("orders"), admin);
    foreach (i; 0 .. 3)
      send(c, admin, "orders", `{"n": 1}`, "", acme);
    assert(failsWith(IsuErrorKind.ruleViolation, () { send(c, admin, "orders", `{"n": 1}`, "", acme); }), "3 per day");
    createContent(c, admin); // tenant t is not registered: unlimited
    flows.deploy(t, IntegrationFlowId("orders"), admin);
    foreach (i; 0 .. 5)
      send(c, admin, "orders", `{"n": 1}`);
    foreach (i; 0 .. 5)
      apiProxies.create(createCommand(acme, admin, "api" ~ i.to!string, ApiProxyInput("Api" ~ i.to!string, "", "",
          "1.0.0", "/api" ~ i.to!string, "https://erp.example.com")));
    assert(failsWith(IsuErrorKind.ruleViolation, () {
        apiProxies.create(createCommand(acme, admin, "api5", ApiProxyInput("Api5", "", "", "1.0.0", "/api5",
          "https://erp.example.com")));
      }), "5 API proxies on free");
    auto stats = statistics.compute(acme);
    assert(stats.flowQuota == 2 && stats.messageQuota == 3 && stats.messagesLast24h == 3 && stats.deployedFlows == 1,
      statisticsRow(stats).toString);
    assert(notifications.list(acme, as("boss", "Admin"), "en").any!(n => n.kind == "quota"));
    // suspension and offboarding
    tenants.update(updateCommand(provider, admin, "acme", TenantInput("", "", "", "suspended"), "status"));
    assert(!tenants.isActive(acme));
    assert(failsWith(IsuErrorKind.unauthorized, () { authentication.login(login); }));
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(flows.list(acme, system).length == 0 && messages.list(acme, system).length == 0
        && users.listUsers(acme).length == 0 && flows.list(t, system).length == 1);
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
  r.id = "ana";
  r.password = "analyst password";
  r.roles = ["IntegrationDeveloper"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(IsuErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "ana";
  login.password = "analyst password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Operate", "Develop"], ok.scopes.to!string);
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "ana" && ctx.hasScope("Develop"));

  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("ana");
  profile.language = "de";
  profile.displayName = "Ana Analyst";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Ana Analyst");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("ana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new analyst password";
  assert(failsWith(IsuErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "analyst password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new analyst password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(IsuErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new analyst password";
  assert(failsWith(IsuErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "ana"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("ana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(IsuErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("ana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(IsuErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(IsuErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Operator"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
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

  auto pkg = parseJsonString(`{"id":"o2c","name":"Order to Cash","version":"1.2.0","tags":["sales","erp"]}`);
  assert(status(() { c.engine.create(viewer, "IntegrationPackages", pkg); }) == 403);
  RequestContext dev = viewer;
  dev.userId = "dev";
  dev.scopes = ["Read", "Operate", "Develop"];
  auto p = c.engine.create(dev, "IntegrationPackages", pkg);
  assert(p["tagsText"].get!string == "sales, erp" && p["version"].get!string == "1.2.0" && p["status"].get!string == "draft",
    p.toString);
  auto flow = c.engine.create(dev, "IntegrationFlows", parseJsonString(`{"id":"orders","packageId":"o2c",
    "name":"Orders","senderEndpoint":"/orders","receiverEndpoint":"https://erp.example.com/orders",
    "steps":["Content Modifier","Request Reply"]}`));
  assert(flow["packageName"].get!string == "Order to Cash" && flow["stepsText"].get!string == "Content Modifier → Request Reply"
      && flow["runtimeStatus"].get!string == "notDeployed", flow.toString);
  assert(status(() { c.engine.update(dev, "IntegrationFlows", "orders", Json(["version": Json("x")])); }) == 400);
  assert(status(() { c.engine.invoke(viewer, "DeployFlow", Json(["id": Json("orders")])); }) == 403);
  RequestContext ops = viewer;
  ops.userId = "ops";
  ops.scopes = ["Read", "Operate"];
  auto d = c.engine.invoke(ops, "DeployFlow", Json(["id": Json("orders")]));
  assert(d["runtimeStatus"].get!string == "started" && d["deployedBy"].get!string == "ops", d.toString);
  auto m = c.engine.invoke(ops, "SendMessage", Json(["flowId": Json("orders"), "payload": Json(`{"order": 1}`),
      "correlationId": Json("A-1")]));
  assert(m["status"].get!string == "completed" && m["flowName"].get!string == "Orders" && m["channel"].get!string == "ui"
      && m["sizeBytes"].get!long > 0, m.toString);
  auto f = c.engine.invoke(ops, "SendMessage", Json(["flowId": Json("orders"), "payload": Json("simulate-error")]));
  assert(f["status"].get!string == "failed" && f["canRetry"].get!bool, f.toString);
  auto x = c.engine.invoke(ops, "CancelMessage", Json(["id": f["id"]]));
  assert(x["status"].get!string == "cancelled" && !x["canRetry"].get!bool);
  assert(c.engine.read(viewer, "IntegrationFlows", "orders")["messageCount"].get!long == 2);
  auto page = c.engine.query(viewer, "MessageLogs", ["$filter": "status eq 'completed'"]);
  assert(page.total == 1 && page.rows[0]["correlationId"].get!string == "A-1");
  RequestContext cfg = viewer;
  cfg.userId = "cfg";
  cfg.scopes = ["Read", "Operate", "Develop", "Configure"];
  c.engine.create(dev, "MessageQueues", parseJsonString(`{"id":"q","name":"q"}`));
  c.engine.create(dev, "TopicSubscriptions", parseJsonString(`{"id":"s","queueId":"q","name":"s","topicPattern":"a/>"}`));
  auto pub = c.engine.invoke(ops, "PublishEvent", Json(["topic": Json("a/b"), "payload": Json("{}")]));
  assert(pub["enqueued"].get!long == 1 && pub["queues"].get!string == "q", pub.toString);
  assert(c.engine.read(viewer, "MessageQueues", "q")["messageCount"].get!long == 1);
  assert(c.engine.invoke(ops, "PurgeQueue", Json(["id": Json("q")]))["messageCount"].get!long == 0);
  auto acc = c.engine.create(cfg, "ServiceAccounts", parseJsonString(`{"id":"gw","name":"GW","scopes":["Operate"]}`));
  assert(acc["secret"].get!string.length >= 40 && acc["usable"].get!bool && acc["scopesText"].get!string == "Read, Operate");
  assert(c.engine.read(cfg, "ServiceAccounts", "gw")["secret"].type == Json.Type.null_, "shown once");
  assert(status(() { c.engine.invoke(dev, "RotateSecret", Json(["id": Json("gw")])); }) == 403);
  assert(status(() { c.engine.remove(ops, "MessageLogs", m["id"].get!string); }) == 403);
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["packages"].get!long == 1 && stats["deployedFlows"].get!long == 1 && stats["messagesLast24h"].get!long == 2
      && stats["successRatePercent"].get!long == 50 && stats["accounts"].get!long == 1, stats.toString);
  assert(stats["changesLast24h"].get!long > 0, stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "IntegrationPackages", pkg);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.msg == "Fehlende Berechtigung (Scope) 'Develop'", ex.msg);
  try {
    c.engine.read(viewer, "IntegrationFlows", "nope");
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 404 && ex.msg == "Integrationsfluss 'nope' wurde nicht gefunden", ex.msg);
  try {
    c.engine.create(dev, "IntegrationPackages", Json(["name": Json("ORDER TO CASH")]));
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 409 && ex.msg == "Integrationspaket mit dem Namen 'ORDER TO CASH' existiert bereits", ex.msg);
  try {
    c.engine.invoke(ops, "UndeployFlow", Json(["id": Json("orders")]));
    c.engine.invoke(ops, "SendMessage", Json(["flowId": Json("orders"), "payload": Json("x")]));
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 422 && ex.msg == "Integrationsfluss 'orders' ist nicht gestartet: zuerst deployen", ex.msg);
}

/// Notifications: failed messages, failing webhooks, changes of others; the search.
unittest {
  auto c = newContainer();
  auto dev = as("dev", "Develop");
  auto ops = as("ops", "Operate");
  createContent(c, dev);
  c.ports.flows.deploy(t, IntegrationFlowId("orders"), ops);
  send(c, ops, "orders", "<not json/>", "ORD-77");
  auto opsNotes = c.ports.notifications.list(t, ops, "en");
  assert(opsNotes.any!(n => n.kind == "failedMessages" && n.targetId == "orders" && n.priority == NotificationPriority.high),
    opsNotes.map!(n => n.kind).array.to!string);
  auto deNotes = c.ports.notifications.list(t, as("otto", "Operate"), "de");
  assert(deNotes.any!(n => n.title == "Fehlgeschlagene Nachrichten im Fluss 'orders'"), deNotes.map!(n => n.title).array.to!string);
  assert(deNotes.any!(n => n.kind == "change"), "changes of others");
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "failedMessages"), "Operate only");
  auto hits = c.ports.search.search(t, "order", 20, as("vic", "Read"));
  assert(hits.any!(h => h.type == "package") && hits.any!(h => h.type == "flow") && hits.any!(h => h.type == "mapping")
      && hits.any!(h => h.type == "message" && h.title == "ORD-77"), hits.map!(h => h.type ~ ":" ~ h.id).array.to!string);
  assert(c.ports.search.search(t, "admin", 20, as("vic", "Read")).all!(h => h.type != "user"));
  assert(c.ports.search.search(t, "", 20, as("vic", "Read")).length == 0);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.packages == 3 && r.flows == 5 && r.mappings == 3 && r.apiProxies == 4 && r.queues == 4 && r.partners == 3
      && r.webhooks == 2 && r.accounts == 2 && r.messages == 14, resultJson(r).toString);
  assert(failsWith(IsuErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.deployedFlows == 3 && s.failedDeployments == 1 && s.flowsWithChanges == 1 && s.failedLast24h == 3
      && s.openFailures == 1 && s.publishedApis == 2 && s.fullQueues == 1 && s.failingWebhooks == 1 && s.accounts == 2,
      statisticsRow(s).toString);
  auto notes = c.ports.notifications.list(t, Caller.withScopes("max.manager", normalizeScopes(["Configure"])), "en");
  foreach (kind; ["failedMessages", "failedDeployment", "undeployedChanges", "fullQueue", "failingWebhook", "expiringAccount"])
    assert(notes.any!(n => n.kind == kind), kind ~ " in " ~ notes.map!(n => n.kind).array.to!string);
  auto caps = capabilitiesJson("memory", "jwt", IsuPolicy.init);
  assert(caps["adapters"].length == 15 && caps["builtInRoles"].length == 5, caps.toString);
}
