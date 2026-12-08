/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: the routing
/// configuration (conditions, actions with fallbacks, subscriptions with
/// snoozing), sending events (matching, deduplicated deliveries, retries,
/// fallbacks, stored and undelivered events), the scopes (Read / Produce /
/// Operate / Configure / Admin), the built-in login, the OData engine with
/// scope enforcement, German messages, housekeeping, demo content and every
/// storage backend (MongoDB only with ALERT_NOTIFICATION_TEST_MONGO_URI).
module alert_notification_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.alert_notification;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private AnsContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new AnsContainer(loadAnsConfig(o, "/nonexistent"), storage,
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

/// Conditions, actions (a store, a mail, an unreachable hook with the mail as
/// fallback) and two subscriptions that both reach the store.
private void setUpRouting(AnsContainer c, Caller caller) {
  with (c.ports) {
    conditions.create(createCommand(t, caller, "critical", ConditionInput("Critical", "", "severity", "",
        "greaterThan", "warning", false, [])));
    conditions.create(createCommand(t, caller, "prod", ConditionInput("Production", "", "tag", "env", "equals",
        "prod", true, [])));
    conditions.create(createCommand(t, caller, "deploy", ConditionInput("Deployments", "", "eventType", "",
        "startsWith", "deploy", false, [])));
    actions.create(createCommand(t, caller, "store", ActionInput("Store", "", "store", "enabled", "", "", [])));
    actions.create(createCommand(t, caller, "mail", ActionInput("Mail", "", "email", "enabled",
        "ops@example.com; oncall@example.com", "", [])));
    actions.create(createCommand(t, caller, "hook", ActionInput("Hook", "", "webhook", "enabled",
        "https://alerts.down.invalid/hook", "mail", [])));
    subscriptions.create(createCommand(t, caller, "prod-critical", SubscriptionInput("Critical production", "",
        ["prod", "critical"], ["store", "hook"], "enabled", [])));
    subscriptions.create(createCommand(t, caller, "deployments", SubscriptionInput("Deployments", "", ["deploy"],
        ["store"], "enabled", [])));
  }
}

private AlertEvent send(AnsContainer c, Caller caller, string type, string severity, string[] tags...) {
  return c.ports.events.create(createCommand(t, caller, "", EventInput(type, "alert", severity,
      type ~ " happened", "", "eu10", "orders", "", "", tags.dup, "")));
}

/// Configure → send → retry → fallback → manual retry, on any storage.
private void routingFlow(AnsContainer c, ManualClock clock) {
  auto manager = as("mia", "Configure");
  auto producer = as("pipeline", "Produce");
  auto operator = as("otto", "Operate");
  setUpRouting(c, manager);
  assert(c.ports.actions.get(t, ActionId("mail"), system).destination == "ops@example.com, oncall@example.com");

  // matches both subscriptions: the store is notified once, the hook fails (retry pending)
  auto e = send(c, producer, "DeploymentFailed", "ERROR", "env = prod", "team=ops");
  assert(e.status == EventStatus.pending && e.subscriptionIds == ["prod-critical", "deployments"], e.status);
  assert(e.deliveryCount == 2 && e.deliveredCount == 1 && e.pendingCount == 1 && e.tags == ["env=prod", "team=ops"]);
  auto deliveries = c.ports.deliveries.list(t, operator);
  assert(deliveries.count!(d => d.isStored) == 1);
  auto hook = deliveries.filter!(d => d.actionId == ActionId("hook")).array[0];
  assert(hook.attempts == 1 && hook.nextAttemptAt > 0 && hook.message.canFind("not reachable"), hook.message);

  // not due yet; then two more attempts → failed for good → fallback to the mail
  assert(c.ports.housekeeping.run(t, UserId("system")).retriedDeliveries == 0);
  clock.advance(61);
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.retriedDeliveries == 1 && r.failedDeliveries == 0, resultJson(r).toString);
  clock.advance(121);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.retriedDeliveries == 1 && r.failedDeliveries == 1 && r.fallbackDeliveries == 1, resultJson(r).toString);
  e = c.ports.events.get(t, e.id, system);
  assert(e.status == EventStatus.partial && e.deliveryCount == 3 && e.deliveredCount == 2 && e.failedCount == 1);
  auto mail = c.ports.deliveries.list(t, system).filter!(d => d.actionId == ActionId("mail")).array;
  assert(mail.length == 1 && mail[0].viaFallback && mail[0].status == DeliveryStatus.delivered);
  auto failedHook = c.ports.deliveries.get(t, hook.id, system);
  assert(failedHook.status == DeliveryStatus.failed && failedHook.attempts == 3);
  auto action = c.ports.actions.get(t, ActionId("hook"), system);
  assert(action.failedCount == 1 && action.deliveredCount == 0);

  // the endpoint is fixed: a manual retry delivers
  ActionInput fixed;
  fixed.destination = "https://alerts.example.com/hook";
  c.ports.actions.update(updateCommand(t, manager, "hook", fixed, "destination"));
  assert(failsWith(AnsErrorKind.forbidden, () { c.ports.deliveries.retry(t, hook.id, producer); }));
  auto retried = c.ports.deliveries.retry(t, hook.id, operator);
  assert(retried.status == DeliveryStatus.delivered && retried.attempts == 1, retried.message);
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.deliveries.retry(t, hook.id, operator); }));
  assert(c.ports.events.get(t, e.id, system).status == EventStatus.delivered);

  // a staging event: only the deployments subscription; an info event: nothing
  assert(send(c, producer, "DeploymentStarted", "info", "env=staging").deliveryCount == 1);
  auto quiet = send(c, producer, "BackupCompleted", "info");
  assert(quiet.status == EventStatus.unmatched && quiet.deliveryCount == 0);
}

unittest {
  auto clock = new ManualClock(nowStdTime());
  routingFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-ans-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  routingFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  routingFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.events.list(t, system).length == 3);
  assert(other.ports.actions.get(t, ActionId("hook"), system).type_ == ActionType.webhook);
  assert(other.ports.deliveries.list(t, system).count!(d => d.viaFallback) == 1);

  auto mongoUri = () @trusted { return environment.get("ALERT_NOTIFICATION_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_alert_notification_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    routingFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Configuration rules: unique names, references, fallbacks, deletion, disabled actions, snoozing, tests.
unittest {
  auto c = newContainer();
  setUpRouting(c, system);
  with (c.ports) {
    assert(failsWith(AnsErrorKind.conflict, () {
        conditions.create(createCommand(t, system, "dup", ConditionInput("CRITICAL", "", "eventType", "", "equals",
          "x", false, [])));
      }), "names are unique, ignoring case");
    assert(failsWith(AnsErrorKind.invalid, () {
        conditions.create(createCommand(t, system, "bad", ConditionInput("Bad", "", "severity", "", "equals", "loud",
          false, [])));
      }));
    auto canon = conditions.create(createCommand(t, system, "sev", ConditionInput("Sev", "", "severity", "",
        "EQUALS", "ERROR", false, [])));
    assert(canon.propertyValue == "error" && canon.predicate == Predicate.equals);
    assert(failsWith(AnsErrorKind.notFound, () {
        subscriptions.create(createCommand(t, system, "s", SubscriptionInput("S", "", ["ghost"], ["store"], "", [])));
      }));
    assert(failsWith(AnsErrorKind.invalid, () {
        subscriptions.create(createCommand(t, system, "s", SubscriptionInput("S", "", [], ["store"], "", [])));
      }));
    assert(failsWith(AnsErrorKind.ruleViolation, () { conditions.remove(t, ConditionId("prod"), system); }));
    assert(failsWith(AnsErrorKind.ruleViolation, () { actions.remove(t, ActionId("store"), system); }));
    assert(failsWith(AnsErrorKind.ruleViolation, () { actions.remove(t, ActionId("mail"), system); }),
      "the fallback of the hook");
    // fallbacks are one level deep
    assert(failsWith(AnsErrorKind.ruleViolation, () {
        actions.create(createCommand(t, system, "page", ActionInput("Page", "", "pagerDuty", "enabled",
          "https://events.example.com", "hook", [])));
      }));
    ActionInput chain;
    chain.fallbackActionId = "store";
    assert(failsWith(AnsErrorKind.ruleViolation, () { actions.update(updateCommand(t, system, "mail", chain,
        "fallbackActionId")); }), "the mail is a fallback itself");
    assert(failsWith(AnsErrorKind.invalid, () {
        actions.create(createCommand(t, system, "x", ActionInput("X", "", "slack", "enabled", "not a url", "", [])));
      }));

    // a disabled action gets nothing; a snoozed subscription matches nothing
    actions.setState(t, ActionId("hook"), "disabled", as("otto", "Operate"));
    auto e = send(c, system, "AppCrashed", "fatal", "env=prod");
    assert(e.deliveryCount == 1 && e.status == EventStatus.delivered);
    auto preview = events.preview(createCommand(t, as("vic", "Read"), "", EventInput("Deploy", "alert", "fatal", "x",
        "", "", "", "", "", ["env=prod"], "")));
    assert(preview.subscriptionIds == ["prod-critical", "deployments"] && preview.actionIds == ["store"]);
    assert(preview.actionsText == "Store", preview.actionsText);
    subscriptions.snooze(t, SubscriptionId("prod-critical"), 30, as("otto", "Operate"));
    assert(send(c, system, "AppCrashed", "fatal", "env=prod").status == EventStatus.unmatched);
    assert(failsWith(AnsErrorKind.ruleViolation, () {
        subscriptions.snooze(t, SubscriptionId("prod-critical"), 60 * 24 * 31, system);
      }));
    subscriptions.snooze(t, SubscriptionId("prod-critical"), 0, system);
    assert(subscriptions.get(t, SubscriptionId("prod-critical"), system).isActiveAt(nowStdTime()));

    // tests do not count for events or KPIs
    assert(failsWith(AnsErrorKind.ruleViolation, () { actions.sendTest(t, ActionId("hook"), system); }), "disabled");
    auto probe = actions.sendTest(t, ActionId("mail"), as("otto", "Operate"));
    assert(probe.test && probe.status == DeliveryStatus.delivered && probe.message == "Mail sent to 2 recipients");
    actions.setState(t, ActionId("hook"), "enabled", system);
    auto failing = actions.sendTest(t, ActionId("hook"), system);
    assert(failing.status == DeliveryStatus.failed && failing.attempts == 1, "a test is one attempt, no fallback");
    assert(actions.get(t, ActionId("mail"), system).deliveredCount == 0);
    assert(statistics.compute(t).deliveries == 1, "the AppCrashed event; tests do not count");

    // events cannot change; deleting needs Configure and removes the deliveries
    assert(failsWith(AnsErrorKind.ruleViolation, () {
        events.update(updateCommand(t, system, e.id.value, EventInput.init, "subject"));
      }));
    assert(failsWith(AnsErrorKind.forbidden, () { events.remove(t, e.id, as("p", "Operate")); }));
    events.remove(t, e.id, as("mia", "Configure"));
    assert(deliveries.list(t, system).all!(d => d.eventId != e.id));
    // event validation
    assert(failsWith(AnsErrorKind.invalid, () { send(c, system, "bad type", "info"); }));
    assert(failsWith(AnsErrorKind.invalid, () { send(c, system, "X", "loud"); }));
    assert(failsWith(AnsErrorKind.invalid, () { send(c, system, "X", "info", "no-equals-sign"); }));
    assert(failsWith(AnsErrorKind.invalid, () {
        events.create(createCommand(t, system, "", EventInput("X", "", "", "s", "", "", "", "", "", [],
          isoTimeText(plusDays(nowStdTime(), 1)))));
      }), "too far in the future");
  }
  assert(c.audit.types.canFind("subscription.snoozed") && c.audit.types.canFind("action.tested"));
}

/// Scopes: Read reads, Produce sends, Operate operates the routing, Configure maintains it.
unittest {
  auto c = newContainer();
  setUpRouting(c, system);
  auto viewer = as("vic", "Read");
  auto producer = as("app", "Produce");
  auto operator = as("otto", "Operate");
  assert(c.ports.subscriptions.list(t, viewer).length == 2 && c.ports.deliveries.list(t, viewer).length == 0);
  assert(failsWith(AnsErrorKind.forbidden, () { send(c, viewer, "X", "info"); }), "sending needs Produce");
  send(c, producer, "DeploymentDone", "info");
  assert(failsWith(AnsErrorKind.forbidden, () {
      c.ports.subscriptions.snooze(t, SubscriptionId("deployments"), 10, producer);
    }), "snoozing needs Operate");
  c.ports.subscriptions.setState(t, SubscriptionId("deployments"), "disabled", operator);
  assert(failsWith(AnsErrorKind.forbidden, () {
      c.ports.conditions.create(createCommand(t, operator, "x", ConditionInput("X", "", "eventType", "", "equals",
        "x", false, [])));
    }), "the configuration needs Configure");
  assert(failsWith(AnsErrorKind.forbidden, () { c.ports.actions.sendTest(t, ActionId("store"), producer); }));
  assert(c.audit.types.canFind("subscription.disabled"));
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "pia";
  r.password = "operator password";
  r.roles = ["AlertOperator"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(AnsErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "pia";
  login.password = "operator password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Produce", "Operate"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "pia" && ctx.hasScope("Operate"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(AnsErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "operator password";
  assert(failsWith(AnsErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("pia"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("pia");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("EventProducer"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, the REST payload format and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpRouting(c, Caller.system);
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

  auto event = normalizeEventPayload(parseJsonString(`{"eventType":"DeploymentFailed","severity":"ERROR",
    "category":"EXCEPTION","subject":"Deployment of orders failed","status":"delivered",
    "affectedResource":{"name":"orders","type":"Cloud Foundry Application","instance":"0","tags":{"env":"prod"}}}`));
  assert(status(() { c.engine.create(viewer, "Events", event); }) == 403);
  RequestContext producer = viewer;
  producer.userId = "pipeline";
  producer.scopes = ["Read", "Produce"];
  auto row = c.engine.create(producer, "Events", event);
  assert(row["status"].get!string == "pending" && row["severity"].get!string == "error", row.toString);
  assert(row["resourceName"].get!string == "orders" && row["subscriptionsText"].get!string == "Critical production, Deployments");
  auto id = row["id"].get!string;
  assert(status(() { c.engine.update(producer, "Events", id, Json(["subject": Json("x")])); }) == 405
      || status(() { c.engine.update(producer, "Events", id, Json(["subject": Json("x")])); }) == 403);
  assert(status(() { c.engine.query(producer, "Users", null); }) == 403);
  assert(status(() { c.engine.create(producer, "Conditions", Json(["name": Json("x"), "propertyKey": Json("eventType"),
        "predicate": Json("equals"), "propertyValue": Json("x")])); }) == 403);

  auto deliveries = c.engine.query(viewer, "Deliveries", ["$filter": "eventId eq '" ~ id ~ "'"]);
  assert(deliveries.total == 2, deliveries.total.to!string);
  auto stored = c.engine.query(viewer, "Deliveries", ["$filter": "stored eq true"]);
  assert(stored.total == 1 && stored.rows[0]["actionName"].get!string == "Store");
  auto preview = c.engine.invoke(viewer, "PreviewRouting", Json(["eventType": Json("DeployX"),
      "subject": Json("x"), "severity": Json("info"), "tags": Json([Json("env=prod")])]));
  assert(preview["subscriptionIds"].get!string == "deployments" && preview["actionsText"].get!string == "Store");
  import std.exception : collectException;
  assert(collectException!EntitySetException(c.engine.invoke(viewer, "PreviewRouting", Json(["eventType": Json("D"),
      "subject": Json("x"), "tags": Json("env=prod")]))) !is null, "tags are a list");
  auto sub = c.engine.read(viewer, "Subscriptions", "prod-critical");
  assert(sub["conditionIdsText"].get!string == "Production, Critical" && sub["matchedCount"].get!long == 1);
  auto cond = c.engine.read(viewer, "Conditions", "critical");
  assert(cond["expression"].get!string == "severity > warning" && cond["subscriptionCount"].get!long == 1);
  RequestContext operator = viewer;
  operator.userId = "otto";
  operator.scopes = ["Read", "Produce", "Operate"];
  assert(status(() { c.engine.invoke(viewer, "SnoozeSubscription", Json(["id": Json("deployments"),
        "minutes": Json(15)])); }) == 403);
  auto snoozed = c.engine.invoke(operator, "SnoozeSubscription", Json(["id": Json("deployments"), "minutes": Json(15)]));
  assert(!snoozed["active"].get!bool && snoozed["snoozedUntil"].type == Json.Type.string);
  auto test = c.engine.invoke(operator, "TestAction", Json(["id": Json("mail")]));
  assert(test["test"].get!bool && test["status"].get!string == "delivered");
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["events"].get!long == 1 && stats["pendingDeliveries"].get!long == 1 && stats["storedEvents"].get!long == 1);
  assert(stats["snoozedSubscriptions"].get!long == 1 && stats["criticalEventsLast24h"].get!long == 1);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Events", event);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Produce'", e.msg);
  try {
    c.engine.read(viewer, "Deliveries", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Zustellung 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.invoke(operator, "RetryDelivery", Json(["id": stored.rows[0]["id"]]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg.startsWith("Zustellung '"), e.msg);
}

/// Housekeeping: snoozes end, old events and tests are removed, the audit log is purged.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpRouting(c, system);
  c.ports.subscriptions.snooze(t, SubscriptionId("deployments"), 60, system);
  send(c, system, "DeploymentFailed", "error", "env=prod");
  c.ports.actions.sendTest(t, ActionId("mail"), system);
  clock.advance(3601);
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.endedSnoozes == 1 && r.retriedDeliveries == 1, resultJson(r).toString);
  assert(c.ports.subscriptions.get(t, SubscriptionId("deployments"), system).snoozedUntil == 0);
  clock.advance(40 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredEvents == 1 && r.logEntries > 0, resultJson(r).toString);
  assert(c.ports.events.list(t, system).length == 0 && c.ports.deliveries.list(t, system).length == 0);
  assert(c.audit.types.canFind("subscription.resumed") && c.audit.types.canFind("housekeeping.done"));
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.conditions == 7 && r.actions == 6 && r.subscriptions == 4 && r.events == 6, resultJson(r).toString);
  assert(failsWith(AnsErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  with (c.ports) {
    auto evs = events.list(t, system);
    assert(evs.count!(e => e.status == EventStatus.unmatched) == 1, evs.map!(e => e.status).array.to!string);
    assert(evs.count!(e => e.status == EventStatus.pending) == 2, evs.map!(e => e.status).array.to!string);
    assert(!subscriptions.get(t, SubscriptionId("security"), system).isActiveAt(nowStdTime()));
  }
  auto s = c.ports.statistics.compute(t);
  assert(s.activeSubscriptions == 3 && s.snoozedSubscriptions == 1 && s.enabledActions == 5, statisticsRow(s).toString);
  assert(s.pendingDeliveries == 2 && s.storedEvents == 5 && s.unmatchedEvents == 1, statisticsRow(s).toString);
  auto caps = capabilitiesJson("memory", "jwt", AnsPolicy.init);
  assert(caps["actionTypes"].length == 8 && caps["builtInRoles"].length == 5);
}
