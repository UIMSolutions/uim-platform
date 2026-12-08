/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: instances, flags and
/// rules (names, variations, archived flags, copies, cascades), the
/// evaluation (rules, rollouts, counters written by the housekeeping), the
/// scopes (Read / Evaluate / Toggle / Configure / Admin), the built-in
/// login, the OData engine with scope enforcement, German messages,
/// notifications, the central search, demo content and every storage
/// backend (MongoDB only with FEATURE_FLAGS_TEST_MONGO_URI).
module feature_flags_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.feature_flags;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private FflContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new FflContainer(loadFflConfig(o, "/nonexistent"), storage,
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

/// Two instances, a boolean flag with three rules and a string flag.
private void setUpFlags(FflContainer c, Caller caller) {
  with (c.ports) {
    instances.create(createCommand(t, caller, "shop-dev", InstanceInput("Shop (dev)", "", "development", [])));
    instances.create(createCommand(t, caller, "shop-prod", InstanceInput("Shop (prod)", "", "production", [])));
    flags.create(createCommand(t, caller, "checkout", FlagInput("shop-dev", "new-checkout", "One-page checkout",
        "boolean", "enabled", null, "false", "false", "", "team-checkout", [])));
    flags.create(createCommand(t, caller, "search", FlagInput("shop-dev", "search-engine", "", "string", "enabled",
        ["classic", "semantic"], "classic", "classic", "", "", [])));
    rules.create(createCommand(t, caller, "beta", RuleInput("checkout", "Beta testers", "", "identifiers", 10, true,
        "true", ["ada", "bob"], 0, "", "equals", null)));
    rules.create(createCommand(t, caller, "dach", RuleInput("checkout", "DACH", "", "attribute", 20, true, "true", null,
        0, "country", "in", ["DE", "AT", "CH"])));
    rules.create(createCommand(t, caller, "half", RuleInput("checkout", "Half", "", "percentage", 30, true, "true", null,
        50, "", "equals", null)));
  }
}

private EvaluationResult eval(FflContainer c, string flag, string identifier, string[string] attributes = null) {
  return c.ports.evaluation.evaluate(t, InstanceId("shop-dev"), flag, EvaluationContext(identifier, attributes), system);
}

/// Maintain → evaluate → count → housekeeping, on any storage.
private void flagFlow(FflContainer c, ManualClock clock) {
  setUpFlags(c, system);
  with (c.ports) {
    auto r = eval(c, "new-checkout", "ada");
    assert(r.variation == "true" && r.reason == EvaluationReason.rule && r.ruleId == "beta", r.to!string);
    r = eval(c, "new-checkout", "zoe", ["country": "at"]);
    assert(r.ruleId == "dach", "attribute values ignore case");
    // a sticky 50 % rollout: some identifiers in, some out, always the same
    size_t reached;
    foreach (i; 0 .. 200) {
      auto who = "user-" ~ i.to!string;
      auto first = eval(c, "new-checkout", who).variation;
      assert(eval(c, "new-checkout", who).variation == first, "sticky");
      if (first == "true")
        reached++;
    }
    assert(reached > 60 && reached < 140, reached.to!string);
    r = eval(c, "unknown-flag", "ada");
    assert(r.reason == EvaluationReason.notFound && r.variation == "");
    auto all = evaluation.evaluateAll(t, InstanceId("shop-dev"), null, EvaluationContext("ada"), system);
    assert(all.map!(x => x.flagName).array == ["new-checkout", "search-engine"]);
    assert(all[1].variation == "classic" && all[1].reason == EvaluationReason.fallthrough);

    // counted in memory, visible at once, written by the housekeeping
    auto pendingFlag = flags.withPending(t, [flags.get(t, FlagId("checkout"), system)])[0];
    assert(pendingFlag.evaluationCount == 403, pendingFlag.evaluationCount.to!string);
    assert(flags.get(t, FlagId("checkout"), system).evaluationCount == 0, "nothing written yet");
    clock.advance(60);
    auto h = housekeeping.run(t, UserId("system"));
    assert(h.flushedFlags == 2 && h.flushedEvaluations == 404, resultJson(h).toString);
    auto stored = flags.get(t, FlagId("checkout"), system);
    assert(stored.evaluationCount == 403 && stored.lastEvaluatedAt > 0);
    assert(rules.get(t, RuleId("beta"), system).matchedCount == 2, "ada alone + in the batch");
    assert(flags.withPending(t, [stored])[0].evaluationCount == 403, "drained");

    // switching
    flags.setState(t, FlagId("checkout"), "disabled", system);
    r = eval(c, "new-checkout", "ada");
    assert(r.variation == "false" && r.reason == EvaluationReason.off);
    flags.setState(t, FlagId("checkout"), "archived", system);
    assert(eval(c, "new-checkout", "ada").reason == EvaluationReason.archived);
    assert(evaluation.evaluateAll(t, InstanceId("shop-dev"), null, EvaluationContext("ada"), system).length == 1,
      "archived flags are left out");
    flags.setState(t, FlagId("checkout"), "restore", system);
    assert(flags.get(t, FlagId("checkout"), system).state == FlagState.disabled);
  }
}

unittest {
  auto clock = new ManualClock(nowStdTime());
  flagFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-ffl-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  flagFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  flagFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.flags.list(t, system).length == 2);
  assert(other.ports.rules.listOf(t, FlagId("checkout"), system).map!(r => r.id.value).array == ["beta", "dach", "half"]);
  assert(other.ports.flags.get(t, FlagId("checkout"), system).evaluationCount == 403);

  auto mongoUri = () @trusted { return environment.get("FEATURE_FLAGS_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_feature_flags_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    flagFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Management rules: unique names, variations, fixed attributes, archived flags, copies, cascades.
unittest {
  auto c = newContainer();
  setUpFlags(c, system);
  with (c.ports) {
    assert(failsWith(FflErrorKind.conflict, () {
        instances.create(createCommand(t, system, "", InstanceInput("shop (DEV)", "", "test", [])));
      }), "instance names are unique");
    assert(failsWith(FflErrorKind.conflict, () {
        flags.create(createCommand(t, system, "", FlagInput("shop-dev", "NEW-checkout", "", "boolean", "", null, "", "",
          "", "", [])));
      }), "flag names are unique per instance");
    auto other = flags.create(createCommand(t, system, "", FlagInput("shop-prod", "new-checkout", "", "boolean", "",
        null, "", "", "", "", [])));
    assert(other.state == FlagState.disabled && other.defaultVariation == "true" && other.offVariation == "false");
    assert(failsWith(FflErrorKind.notFound, () {
        flags.create(createCommand(t, system, "", FlagInput("ghost", "x", "", "boolean", "", null, "", "", "", "", [])));
      }));
    // canonical variations, defaults of string flags
    auto num = flags.create(createCommand(t, system, "size", FlagInput("shop-dev", "page-size", "", "number", "",
        [" 24 ", "48.0", "96"], "", "", "2030-01-31", "", [])));
    assert(num.variations == ["24", "48", "96"] && num.defaultVariation == "24" && num.offVariation == "96");
    assert(isoTimeText(num.expiresAt) == "2030-01-31T23:59:59Z", isoTimeText(num.expiresAt));
    assert(failsWith(FflErrorKind.invalid, () {
        flags.create(createCommand(t, system, "", FlagInput("shop-dev", "bad", "", "number", "", ["1", "x"], "", "", "",
          "", [])));
      }));
    assert(failsWith(FflErrorKind.invalid, () {
        flags.update(updateCommand(t, system, "checkout", FlagInput("", "renamed"), "name"));
      }), "the name is fixed");
    auto widened = flags.update(updateCommand(t, system, "search",
        FlagInput.init.withVariations(["classic", "semantic", "hybrid"]), "variations"));
    assert(widened.variations.length == 3);
    rules.create(createCommand(t, system, "sem", RuleInput("search", "Gold", "", "attribute", 1, true, "semantic", null,
        0, "plan", "equals", ["gold"])));
    assert(failsWith(FflErrorKind.ruleViolation, () {
        flags.update(updateCommand(t, system, "search", FlagInput.init.withVariations(["classic", "hybrid"]), "variations"));
      }), "a rule serves semantic");
    assert(failsWith(FflErrorKind.invalid, () {
        rules.create(createCommand(t, system, "", RuleInput("search", "x", "", "attribute", 1, true, "nope", null, 0,
          "plan", "equals", ["a"])));
      }), "unknown variation");
    assert(failsWith(FflErrorKind.invalid, () {
        rules.create(createCommand(t, system, "", RuleInput("search", "x", "", "attribute", 1, true, "classic", null, 0,
          "plan", "equals", ["a", "b"])));
      }), "equals compares with one value");

    // archived flags are read only
    flags.setState(t, FlagId("search"), "archived", system);
    assert(failsWith(FflErrorKind.ruleViolation, () {
        flags.update(updateCommand(t, system, "search", FlagInput("", "", "x"), "description"));
      }));
    assert(failsWith(FflErrorKind.ruleViolation, () {
        rules.update(updateCommand(t, system, "sem", RuleInput("", "Platinum"), "name"));
      }));
    assert(failsWith(FflErrorKind.ruleViolation, () { flags.setState(t, FlagId("checkout"), "restore", system); }));

    // copy into another instance: disabled, with its rules
    auto copy = flags.copy(t, FlagId("search"), InstanceId("shop-prod"), system);
    assert(copy.instanceId == InstanceId("shop-prod") && copy.state == FlagState.disabled && copy.name == "search-engine");
    assert(rules.listOf(t, copy.id, system).length == 1);
    assert(failsWith(FflErrorKind.ruleViolation, () { flags.copy(t, FlagId("search"), InstanceId("shop-dev"), system); }));
    assert(failsWith(FflErrorKind.conflict, () { flags.copy(t, FlagId("checkout"), InstanceId("shop-prod"), system); }),
      "shop-prod already has new-checkout");

    // cascades
    flags.remove(t, FlagId("checkout"), system);
    assert(rules.list(t, system).all!(r => r.flagId != FlagId("checkout")));
    instances.remove(t, InstanceId("shop-prod"), system);
    assert(flags.list(t, system).all!(f => f.instanceId == InstanceId("shop-dev")) && rules.list(t, system).length == 1);
  }
  assert(c.audit.types.canFind("flag.copied") && c.audit.types.canFind("flag.archived"));
}

/// Test helper: a flag input with variations.
private FlagInput withVariations(FlagInput i, string[] variations) {
  i.variations = variations;
  return i;
}

/// Scopes: Read reads, Evaluate evaluates, Toggle switches, Configure maintains.
unittest {
  auto c = newContainer();
  setUpFlags(c, system);
  auto viewer = as("vic", "Read");
  auto app = as("app", "Evaluate");
  auto operator = as("otto", "Toggle");
  with (c.ports) {
    assert(flags.list(t, viewer).length == 2);
    assert(failsWith(FflErrorKind.forbidden, () {
        evaluation.evaluate(t, InstanceId("shop-dev"), "new-checkout", EvaluationContext("ada"), viewer);
      }));
    assert(evaluation.evaluate(t, InstanceId("shop-dev"), "new-checkout", EvaluationContext("ada"), app).variation == "true");
    assert(failsWith(FflErrorKind.forbidden, () { flags.setState(t, FlagId("checkout"), "disabled", app); }));
    flags.setState(t, FlagId("checkout"), "disabled", operator);
    assert(failsWith(FflErrorKind.forbidden, () {
        flags.update(updateCommand(t, operator, "checkout", FlagInput("", "", "x"), "description"));
      }));
    assert(failsWith(FflErrorKind.forbidden, () { flags.copy(t, FlagId("checkout"), InstanceId("shop-prod"), operator); }));
    flags.update(updateCommand(t, as("mia", "Configure"), "checkout", FlagInput("", "", "x"), "description"));
    assert(failsWith(FflErrorKind.forbidden, () { search.search(t, "x", 10, Caller.withScopes("nobody", [])); }));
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
  r.id = "pia";
  r.password = "operator password";
  r.roles = ["FlagOperator"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(FflErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "pia";
  login.password = "operator password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Evaluate", "Toggle"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "pia" && ctx.hasScope("Toggle"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(FflErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "operator password";
  assert(failsWith(FflErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  // the administrator sees the lock and the failed logins in the notifications
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "pia"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("pia"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(FflErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("pia");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(FflErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(FflErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("FlagConsumer"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpFlags(c, Caller.system);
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

  auto flag = parseJsonString(`{"instanceId":"shop-dev","name":"dark-mode","type":"string",
    "variations":["light","dark","auto"],"defaultVariation":"auto","offVariation":"light","expiresAt":"2030-06-30T23:59:59Z"}`);
  assert(status(() { c.engine.create(viewer, "Flags", flag); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Evaluate", "Toggle", "Configure"];
  auto row = c.engine.create(manager, "Flags", flag);
  assert(row["state"].get!string == "disabled" && row["variationsText"].get!string == "light | dark | auto", row.toString);
  assert(row["instanceName"].get!string == "Shop (dev)" && row["temporary"].get!bool && !row["expired"].get!bool);
  auto id = row["id"].get!string;
  assert(status(() { c.engine.update(manager, "Flags", id, Json(["type": Json("boolean")])); }) == 400, "type is fixed");
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);

  auto rules = c.engine.query(viewer, "Rules", ["$filter": "flagId eq 'checkout'", "$orderby": "priority"]);
  assert(rules.total == 3 && rules.rows[1]["summary"].get!string == "country in DE, AT, CH", rules.rows[1].toString);
  auto created = c.engine.create(manager, "Rules", parseJsonString(`{"flagId":"` ~ id ~ `","name":"Night owls",
    "ruleType":"attribute","attribute":"hour","operator":"greaterThan","values":["21"],"variation":"dark","priority":5}`));
  assert(created["instanceId"].get!string == "shop-dev" && created["summary"].get!string == "hour > 21");

  assert(status(() { c.engine.invoke(viewer, "SetFlagState", Json(["id": Json(id), "state": Json("enabled")])); }) == 403);
  auto on = c.engine.invoke(manager, "SetFlagState", Json(["id": Json(id), "state": Json("enabled")]));
  assert(on["enabled"].get!bool);
  RequestContext app = viewer;
  app.userId = "app";
  app.scopes = ["Read", "Evaluate"];
  auto e = c.engine.invoke(app, "EvaluateFlag", Json(["instanceId": Json("shop-dev"), "flagName": Json("dark-mode"),
      "identifier": Json("ada"), "attributes": Json([Json("hour=23")])]));
  assert(e["variation"].get!string == "dark" && e["reason"].get!string == "rule" && e["ruleName"].get!string == "Night owls");
  assert(evaluationRow(c.ports.evaluation.evaluate(t, InstanceId("shop-dev"), "dark-mode", EvaluationContext("x"),
      system))["value"].get!string == "auto");
  auto copied = c.engine.invoke(manager, "CopyFlag", Json(["id": Json(id), "instanceId": Json("shop-prod")]));
  assert(copied["instanceId"].get!string == "shop-prod" && copied["ruleCount"].get!long == 1);
  auto instance = c.engine.read(viewer, "Instances", "shop-dev");
  assert(instance["flagCount"].get!long == 3 && instance["enabledFlagCount"].get!long == 3);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["flags"].get!long == 4 && stats["temporaryFlags"].get!long == 2 && stats["rules"].get!long == 5, stats.toString);
  assert(stats["evaluations"].get!long == 2 && stats["changesLast24h"].get!long > 0, stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Flags", flag);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.msg == "Fehlende Berechtigung (Scope) 'Configure'", ex.msg);
  try {
    c.engine.read(viewer, "Rules", "nope");
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 404 && ex.msg == "Regel 'nope' wurde nicht gefunden", ex.msg);
  try {
    c.engine.create(manager, "Flags", flag);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 409 && ex.msg == "Serviceinstanz 'Shop (dev)' hat bereits ein Flag 'dark-mode'", ex.msg);
}

/// Notifications: expired, expiring and unused flags, changes of others; the central search.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpFlags(c, as("mia", "Configure"));
  with (c.ports) {
    flags.create(createCommand(t, as("mia", "Configure"), "promo", FlagInput("shop-prod", "black-friday", "", "boolean", "enabled", null,
        "", "", isoTimeText(plusDays(clock.now, 3)), "", [])));
    auto mine = notifications.list(t, as("mia", "Read"), "en");
    assert(!mine.any!(n => n.kind == "change"), "own changes are no news");
    auto others = notifications.list(t, as("vic", "Read"), "de");
    assert(others.any!(n => n.kind == "change" && n.title == "Flag angelegt: new-checkout"), others.map!(n => n.title).array.to!string);
    auto expiring = others.filter!(n => n.kind == "flagExpiring").array;
    assert(expiring.length == 1 && expiring[0].targetId == "promo" && expiring[0].title == "Flag 'black-friday' läuft bald ab");
    clock.advance(4 * 86_400);
    auto expired = notifications.list(t, as("vic", "Read"), "en").filter!(n => n.kind == "flagExpired").array;
    assert(expired.length == 1 && expired[0].priority == NotificationPriority.high, "production");
    assert(housekeeping.run(t, UserId("system")).expiredFlags == 1);
    clock.advance(40 * 86_400);
    auto unused = notifications.list(t, as("vic", "Read"), "en").filter!(n => n.kind == "flagUnused").array;
    assert(unused.length == 3, unused.map!(n => n.title).array.to!string);
    assert(!notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "change"), "older than a day");

    auto hits = search.search(t, "checkout", 10, as("vic", "Read"));
    assert(hits.length >= 1 && hits[0].type == "flag" && hits[0].id == "checkout", hits.to!string);
    hits = search.search(t, "dach", 10, as("vic", "Read"));
    assert(hits.length == 1 && hits[0].type == "rule" && hits[0].parentId == "checkout");
    assert(search.search(t, "shop", 10, as("vic", "Read")).filter!(h => h.type == "instance").array.length == 2);
    assert(search.search(t, "admin", 10, as("vic", "Read")).length == 0 || !search.search(t, "admin", 10,
        as("vic", "Read")).any!(h => h.type == "role"), "roles: admins only");
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(h => h.type == "role" && h.id == "Administrator"));
    assert(search.search(t, "  ", 10, as("vic", "Read")).length == 0);
  }
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.instances == 3 && r.flags == 10 && r.rules == 8 && r.evaluations > 100, resultJson(r).toString);
  assert(failsWith(FflErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.instances == 3 && s.productionInstances == 1 && s.archivedFlags == 1 && s.expiredFlags == 1,
    statisticsRow(s).toString);
  assert(s.evaluations == r.evaluations && s.temporaryFlags == 2, statisticsRow(s).toString);
  auto notes = c.ports.notifications.list(t, Caller.system("admin"), "en");
  assert(notes.any!(n => n.kind == "flagExpired") && notes.any!(n => n.kind == "flagExpiring"));
  auto caps = capabilitiesJson("memory", "jwt", FflPolicy.init);
  assert(caps["flagTypes"].length == 4 && caps["builtInRoles"].length == 5);
}
