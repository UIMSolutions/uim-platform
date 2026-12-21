/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: brokers, queues, topics,
/// subscriptions, schemas, applications and bridges (references, unique
/// names, quotas, deletes), messaging (routing, bridges, selectors, order,
/// acknowledgement, redelivery, dead message queues, expiry, limits),
/// tenants (onboarding, plan quotas, suspension, offboarding), the scopes
/// (Read / Publish / Manage / Admin), the built-in login (users, roles,
/// profile, password, locks), the OData engine with scope enforcement,
/// notifications, the central search, demo content, housekeeping and every
/// storage backend (MongoDB only with EVENT_MESH_TEST_MONGO_URI).
module backend.tests.event_mesh_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.event_mesh;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private EventMeshContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new EventMeshContainer(loadEventMeshConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(parseIsoTime("2026-06-01")));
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

private BrokerServiceInput broker(string name, string status = "running") {
  BrokerServiceInput i;
  i.name = name;
  i.status = status;
  return i;
}

private QueueInput queue(string name, string brokerId = "eu", string dead = "") {
  QueueInput i;
  i.brokerServiceId = brokerId;
  i.name = name;
  i.deadMessageQueue = dead;
  return i;
}

private TopicInput topic(string address, string brokerId = "eu", string schemaId = "") {
  TopicInput i;
  i.brokerServiceId = brokerId;
  i.name = address;
  i.schemaId = schemaId;
  return i;
}

private SubscriptionInput subscription(string name, string filter, string queueId, string brokerId = "eu", string selector = "") {
  SubscriptionInput i;
  i.brokerServiceId = brokerId;
  i.name = name;
  i.topicFilter = filter;
  i.queueId = queueId;
  i.selector = selector;
  return i;
}

private PublishRequest message(string topicString, string payload = "{}", string priority = "normal", string brokerId = "eu") {
  PublishRequest r;
  r.tenantId = t;
  r.caller = Caller.system;
  r.brokerServiceId = brokerId;
  r.topicString = topicString;
  r.payload = payload;
  r.priority = priority;
  return r;
}

private ReceiveRequest from(string queueId, string subscriptionId = "") {
  return ReceiveRequest(t, Caller.system, queueId, subscriptionId);
}

/// eu (queues orders → dead, billing) → bridge → us (queue reports)
private void mesh(EventMeshContainer c) {
  with (c.ports) {
    brokers.create(createCommand(t, system, "eu", broker("EU")));
    brokers.create(createCommand(t, system, "us", broker("US")));
    queues.create(createCommand(t, system, "dead", queue("dead")));
    auto orders = queue("orders", "eu", "dead");
    orders.maxRedeliveryCount = 1;
    queues.create(createCommand(t, system, "orders", orders));
    queues.create(createCommand(t, system, "reports", queue("reports", "us")));
    topics.create(createCommand(t, system, "created", topic("orders/eu/created")));
    subscriptions.create(createCommand(t, system, "s1", subscription("all orders", "orders/>", "orders")));
    subscriptions.create(createCommand(t, system, "s2", subscription("again", "orders/*/created", "orders")));
    subscriptions.create(createCommand(t, system, "urgent", subscription("urgent", ">", "", "eu", "priority = 'urgent'")));
    subscriptions.create(createCommand(t, system, "s3", subscription("reports", "orders/>", "reports", "us")));
    BridgeInput there;
    there.name = "eu to us";
    there.sourceServiceId = "eu";
    there.targetServiceId = "us";
    there.status = "active";
    there.topicSubscriptions = ["orders/>"];
    bridges.create(createCommand(t, system, "there", there));
    auto back = there;
    back.name = "us to eu";
    back.sourceServiceId = "us";
    back.targetServiceId = "eu";
    bridges.create(createCommand(t, system, "back", back));
  }
}

/// Messaging, on any storage.
private void messagingFlow(EventMeshContainer c) {
  mesh(c);
  with (c.ports) {
    // one copy per queue (two subscriptions lead to it), over the bridge, no loop back
    auto r = messages.publish(message("orders/eu/created", `{"n":1}`));
    assert(r.delivered == 2 && r.rejected == 0 && r.brokers == 2, resultJson(r).toString);
    messages.publish(message("orders/eu/created", `{"n":2}`, "low"));
    auto urgent = messages.publish(message("orders/eu/created", `{"n":3}`, "urgent"));
    assert(urgent.delivered == 3, "the selector matches urgent ones");
    assert(queues.loads(t)["orders"].depth == 3 && queues.loads(t)["reports"].depth == 3);
    assert(subscriptions.get(t, EventSubscriptionId("s1"), system).messageCount == 3);

    // urgent first, then the oldest; a queueless subscription keeps its own copy
    auto first = messages.receive(from("orders"));
    assert(first.payload == `{"n":3}` && first.status == MessageStatus.delivered, first.payload);
    messages.acknowledge(t, first.id, system);
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { messages.acknowledge(t, first.id, system); }), "only once");
    assert(messages.receive(from("", "urgent")).payload == `{"n":3}`);
    assert(messages.receive(from("", "urgent")).isNull, "nothing else waits");

    // rejected once: redelivered; twice: dead, a copy is in the dead message queue
    auto second = messages.receive(from("orders"));
    assert(second.payload == `{"n":1}`);
    assert(messages.reject(t, second.id, system).status == MessageStatus.pending);
    second = messages.receive(from("orders"));
    assert(second.payload == `{"n":1}` && second.redeliveryCount == 1, "back at its place");
    assert(messages.reject(t, second.id, system).status == MessageStatus.deadLettered);
    auto dead = messages.receive(from("dead"));
    assert(dead.payload == `{"n":1}` && dead.publicationId == second.publicationId);
    assert(decodeMessage("en", dead.statusReason).canFind("orders"), dead.statusReason);

    // nobody wants it: kept as rejected
    auto lost = messages.publish(message("invoices/eu"));
    assert(lost.delivered == 0 && lost.rejected == 1);
    assert(messages.get(t, EventMessageId(lost.messageIds), system).status == MessageStatus.rejected);

    // directly to a queue; purge and delete
    PublishRequest direct = message("", "x");
    direct.brokerServiceId = "";
    direct.queueId = "dead";
    direct.contentType = "text/plain";
    assert(messages.publish(direct).delivered == 1);
    assert(queues.purge(t, EventQueueId("dead"), system).messages == 2);
    assert(messages.receive(from("dead")).isNull);
  }
}

unittest {
  auto c = newContainer();
  messagingFlow(c);
  foreach (type; ["queue.created", "queue.purged", "message.rejected", "message.deadLettered"])
    assert(c.audit.types.canFind(type), type);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-event-mesh-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  messagingFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  messagingFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.queues.list(t, system).length == 3 && other.ports.messages.list(t, system).length > 5);
  assert(other.ports.bridges.get(t, MeshBridgeId("there"), system).topicSubscriptions == ["orders/>"]);
  assert(other.ports.messages.receive(from("orders")).payload == `{"n":2}`);

  auto mongoUri = () @trusted { return environment.get("EVENT_MESH_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_event_mesh_test_" ~ randomUUID.toString[0 .. 8];
    messagingFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// References, unique names, immutable brokers, deletes in use and the scopes.
unittest {
  auto c = newContainer();
  mesh(c);
  with (c.ports) {
    auto op = as("olga", "Manage");
    void refused(EventMeshErrorKind kind, void delegate() @safe dg, string what = "") {
      assert(failsWith(kind, dg), what);
    }

    refused(EventMeshErrorKind.conflict, () { queues.create(createCommand(t, op, "x", queue("ORDERS"))); }, "unique per broker");
    queues.create(createCommand(t, op, "us-orders", queue("orders", "us")));
    refused(EventMeshErrorKind.notFound, () { queues.create(createCommand(t, op, "x", queue("x", "nope"))); });
    refused(EventMeshErrorKind.ruleViolation, () { queues.create(createCommand(t, op, "x", queue("x", "us", "dead"))); }, "other broker");
    QueueInput loop;
    loop.deadMessageQueue = "orders";
    refused(EventMeshErrorKind.ruleViolation, () {
      queues.update(updateCommand(t, op, "dead", loop, "deadMessageQueue"));
    }, "no ring of dead message queues");
    QueueInput move;
    move.brokerServiceId = "us";
    assert(failsWith(EventMeshErrorKind.invalid, () { queues.update(updateCommand(t, op, "dead", move, "brokerServiceId")); })
        || failsWith(EventMeshErrorKind.ruleViolation, () {
          queues.update(updateCommand(t, op, "dead", move, "brokerServiceId"));
        }), "a queue stays with its broker");
    refused(EventMeshErrorKind.conflict, () {
      auto same = topic("orders/eu/created");
      same.topicString = same.name;
      same.name = "other name";
      topics.create(createCommand(t, op, "x", same));
    }, "topic string unique per broker");
    refused(EventMeshErrorKind.ruleViolation, () { brokers.remove(t, BrokerServiceId("eu"), op); }, "not empty");
    refused(EventMeshErrorKind.ruleViolation, () { queues.remove(t, EventQueueId("orders"), op); }, "in use");
    subscriptions.remove(t, EventSubscriptionId("s3"), op);
    queues.remove(t, EventQueueId("reports"), op);

    // scopes
    auto viewer = as("vic", "Read");
    auto publisher = as("pia", "Publish");
    assert(queues.list(t, viewer).length == 3);
    refused(EventMeshErrorKind.forbidden, () { queues.create(createCommand(t, publisher, "x", queue("x"))); });
    auto m = message("orders/eu/created");
    m.caller = viewer;
    refused(EventMeshErrorKind.forbidden, () { messages.publish(m); });
    m.caller = publisher;
    assert(messages.publish(m).delivered == 1);
    refused(EventMeshErrorKind.forbidden, () { queues.purge(t, EventQueueId("orders"), publisher); });
    refused(EventMeshErrorKind.forbidden, () { messages.remove(t, messages.list(t, viewer)[0].id, publisher); });
    messages.remove(t, messages.list(t, viewer)[0].id, op);
  }
}

/// What may be published: broker state, sizes, topics, schemas, applications, full queues.
unittest {
  auto c = newContainer();
  mesh(c);
  with (c.ports) {
    void refused(PublishRequest r, string what) {
      assert(failsWith(EventMeshErrorKind.ruleViolation, () { messages.publish(r); })
          || failsWith(EventMeshErrorKind.invalid, () { messages.publish(r); }), what);
    }

    refused(message("orders/*/created"), "wildcards");
    refused(message("orders/eu/created", ""), "no payload");
    auto both = message("orders/eu/created");
    both.queueId = "orders";
    refused(both, "topic and queue");

    // schemas: only active ones, contents fixed afterwards, payloads are checked
    SchemaInput s;
    s.name = "Invoice";
    s.schemaContent = `{"type":"object","required":["id"],"properties":{"id":{"type":"string"}}}`;
    schemas.create(createCommand(t, system, "invoice", s));
    assert(failsWith(EventMeshErrorKind.ruleViolation, () {
        topics.create(createCommand(t, system, "inv", topic("invoices/posted", "eu", "invoice")));
      }), "drafts are not usable");
    s.status = "active";
    schemas.update(updateCommand(t, system, "invoice", s, "status"));
    topics.create(createCommand(t, system, "inv", topic("invoices/posted", "eu", "invoice")));
    refused(message("invoices/posted", `{"id":5}`), "wrong type");
    refused(message("invoices/posted", `{}`), "missing member");
    messages.publish(message("invoices/posted", `{"id":"5"}`));
    s.schemaContent = `{"type":"array"}`;
    assert(failsWith(EventMeshErrorKind.ruleViolation, () {
        schemas.update(updateCommand(t, system, "invoice", s, "schemaContent"));
      }), "published contents are fixed");
    s.status = "draft";
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { schemas.update(updateCommand(t, system, "invoice", s, "status")); }));
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { schemas.remove(t, EventSchemaId("invoice"), system); }), "in use");

    // applications
    ApplicationInput a;
    a.brokerServiceId = "eu";
    a.name = "shop";
    a.publishTopics = ["orders/>"];
    applications.create(createCommand(t, system, "shop", a));
    auto r = message("invoices/posted", `{"id":"5"}`);
    r.publisherId = "shop";
    refused(r, "not allowed");
    r.topicString = "orders/eu/created";
    assert(messages.publish(r).delivered == 2);

    // a full queue refuses, others still get the message
    BrokerServiceInput limit;
    limit.maxQueueDepth = 1;
    brokers.update(updateCommand(t, system, "eu", limit, "maxQueueDepth"));
    auto full = messages.publish(message("orders/eu/created"));
    assert(full.delivered == 1 && full.rejected == 1, resultJson(full).toString);

    // a stopped broker
    limit.status = "stopped";
    brokers.update(updateCommand(t, system, "eu", limit, "status"));
    refused(message("orders/eu/created"), "stopped");
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { messages.receive(from("orders")); }));
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes[0].kind == "brokerDown" && notes[0].title.canFind("angehalten"), notes[0].title);
    assert(notes.any!(n => n.kind == "queueBacklog" && n.targetId == "orders"));
    assert(notes.any!(n => n.kind == "undelivered"));
  }
}

/// Time: expiry, the acknowledgement timeout and the retention.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  mesh(c);
  with (c.ports) {
    auto m = message("orders/eu/created", "short");
    m.timeToLive = 60;
    messages.publish(m);
    messages.publish(message("orders/eu/created", "long"));
    clock.advance(61);
    auto got = messages.receive(from("orders"));
    assert(got.payload == "long", "expired ones are skipped");
    auto h = housekeeping.run(t, UserId("system"));
    assert(h.expired == 2 && h.redelivered == 0, resultJson(h).toString);
    assert(queues.loads(t)["dead"].depth == 1, "expired messages of 'orders' go to its dead message queue");
    clock.advance(c.config.policy.ackTimeoutSeconds);
    h = housekeeping.run(t, UserId("system"));
    assert(h.redelivered == 1 && messages.get(t, got.id, system).status == MessageStatus.pending, resultJson(h).toString);
    messages.receive(from("orders"));
    clock.advance(c.config.policy.ackTimeoutSeconds);
    h = housekeeping.run(t, UserId("system"));
    assert(h.deadLettered == 1 && messages.get(t, got.id, system).status == MessageStatus.deadLettered);
    clock.advance(8 * 86_400);
    h = housekeeping.run(t, UserId("system"));
    assert(h.messages == 3, resultJson(h).toString);
    assert(messages.list(t, system).all!(x => x.isOpen), "open messages stay");
  }
}

/// Multi tenancy: onboarding, plan quotas, suspension and offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    TenantInput i;
    i.name = "ACME";
    i.plan = "free";
    i.adminPassword = "acme admin password";
    i.maxQueues = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(EventMeshErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).queues == 2 && tenants.quotaOf(acme).brokers == 1);
    brokers.create(createCommand(acme, system, "eu", broker("EU")));
    assert(failsWith(EventMeshErrorKind.ruleViolation, () {
        brokers.create(createCommand(acme, system, "us", broker("US")));
      }), "broker quota");
    queues.create(createCommand(acme, system, "a", queue("A")));
    queues.create(createCommand(acme, system, "b", queue("B")));
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { queues.create(createCommand(acme, system, "c", queue("C"))); }),
      "queue quota");
    assert(failsWith(EventMeshErrorKind.notFound, () { queues.get(t, EventQueueId("a"), system); }), "tenants are isolated");
    brokers.create(createCommand(t, system, "eu", broker("EU")));
    assert(brokers.list(t, system).length == 1, "the same id in another tenant");
    auto cross = message("", "x");
    cross.brokerServiceId = "";
    cross.queueId = "a";
    assert(failsWith(EventMeshErrorKind.notFound, () { messages.publish(cross); }), "no queue of another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).queueQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(EventMeshErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(EventMeshErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(queues.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The daily message quota of a plan.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxMessagesPerDay = 2;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto tiny = TenantId("tiny");
    brokers.create(createCommand(tiny, system, "eu", broker("EU")));
    auto r = message("a/b");
    r.tenantId = tiny;
    messages.publish(r);
    messages.publish(r);
    assert(failsWith(EventMeshErrorKind.ruleViolation, () { messages.publish(r); }), "messages per day");
    clock.advance(86_401);
    messages.publish(r);
  }
}

/// The built-in login: users, roles, tokens, profile, password, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "dana";
  r.password = "developer password";
  r.roles = ["Operator"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(EventMeshErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Publish", "Manage"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Manage"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dana");
  profile.language = "de";
  profile.displayName = "Dana Developer";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Developer");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new developer password";
  assert(failsWith(EventMeshErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(EventMeshErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      EventMeshErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(EventMeshErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(EventMeshErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(EventMeshErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(EventMeshErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(EventMeshErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Operator"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Publish"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Publish"), role.scopes.to!string);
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
  RequestContext dev = viewer;
  dev.userId = "dana";
  dev.scopes = ["Read", "Publish", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("eu"), "name": Json("EU"), "status": Json("running")]);
  assert(status(() { c.engine.create(viewer, "BrokerServices", body_); }) == 403);
  auto row = c.engine.create(dev, "BrokerServices", body_);
  assert(row["status"].get!string == "running" && row["queues"].get!long == 0, row.toString);
  auto q = c.engine.create(dev, "Queues", Json(["id": Json("orders"), "name": Json("orders"), "brokerServiceId": Json("eu"),
      "openMessages": Json(99)]));
  assert(q["openMessages"].get!long == 0 && q["brokerName"].get!string == "EU", "computed properties are dropped");
  assert(status(() { c.engine.create(dev, "Queues", Json(["name": Json("x"), "color": Json("red")])); }) == 400,
    "unknown properties");
  c.engine.create(dev, "Subscriptions", Json(["id": Json("s"), "name": Json("s"), "brokerServiceId": Json("eu"),
      "topicFilter": Json("orders/>"), "queueId": Json("orders")]));
  auto publication = Json(["brokerServiceId": Json("eu"), "topicString": Json("orders/new"), "payload": Json("{}")]);
  assert(status(() { c.engine.invoke(viewer, "PublishMessage", publication); }) == 403);
  auto published = c.engine.invoke(dev, "PublishMessage", publication);
  assert(published["delivered"].get!long == 1, published.toString);
  assert(status(() { c.engine.create(dev, "EventMessages", Json.emptyObject); }) == 405, "published by the action only");
  auto listed = c.engine.query(viewer, "EventMessages", ["$filter": "status eq 'pending' and queueId eq 'orders'"]);
  assert(listed.total == 1 && listed.rows[0]["queueName"].get!string == "orders");
  assert(c.engine.read(viewer, "Queues", "orders")["openMessages"].get!long == 1);
  auto got = c.engine.invoke(dev, "ReceiveMessage", Json(["queueId": Json("orders")]));
  assert(got["status"].get!string == "delivered");
  auto done = c.engine.invoke(dev, "AcknowledgeMessage", Json(["id": got["id"]]));
  assert(done["status"].get!string == "acknowledged" && done["acknowledgedAt"].type == Json.Type.string);
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["queues"].get!long == 1 && stats["acknowledgedMessages"].get!long == 1
      && stats["publicationsLast24h"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.invoke(dev, "ReceiveMessage", Json(["queueId": Json("orders")]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 404 && e.msg.canFind("Keine wartende Nachricht"), e.msg);
  }
}

/// Notifications (changes of others) and the central search.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto olga = as("olga", "Manage");
    brokers.create(createCommand(t, olga, "eu", broker("EU")));
    queues.create(createCommand(t, olga, "q1", queue("orders.billing")));
    queues.create(createCommand(t, olga, "q2", queue("gone")));
    queues.remove(t, EventQueueId("q2"), olga);
    assert(!notifications.list(t, as("olga", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "change" && n.targetType == "queue" && n.targetId == "q1"
        && n.title.canFind("orders.billing")), notes.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.title.canFind("gone") && n.targetId.length == 0), "the name of what was deleted");

    auto secretMessage = message("", "confidential");
    secretMessage.brokerServiceId = "";
    secretMessage.queueId = "q1";
    secretMessage.correlationId = "order-4711";
    messages.publish(secretMessage);
    auto vic = as("vic", "Read");
    assert(search.search(t, "billing", 10, vic)[0].type == "queue");
    assert(search.search(t, "4711", 10, vic).any!(x => x.type == "message"));
    assert(search.search(t, "confidential", 10, vic).length == 0, "payloads are not searched");
    assert(!search.search(t, "admin", 10, vic).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"));
  assert(r.brokers == 3 && r.queues == 4 && r.topics == 3 && r.subscriptions == 4 && r.messages == 5, resultJson(r).toString);
  assert(failsWith(EventMeshErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.brokers == 3 && s.runningBrokers == 2 && s.publicationsLast24h == 5, s.to!string);
  assert(s.acknowledgedMessages == 1 && s.deadLetteredMessages == 1 && s.rejectedMessages == 1, s.to!string);
  assert(c.ports.queues.loads(t)["us-analytics"].depth == 4, "three European orders came over the bridge");
  assert(c.ports.queues.loads(t)["eu-dead"].depth == 1);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.messages == 3 && h.logEntries > 0, resultJson(h).toString);
}
