/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: the plan catalog, the
/// instance lifecycle (provisioning by the housekeeping, updates, stop,
/// deprovisioning), bindings with credentials, access rules, cache entries
/// with TTL and eviction, backups with restore, the scopes (Read / Operate /
/// Provision / Configure / Admin), the built-in login, the OData engine with
/// scope enforcement, German messages, housekeeping, demo content and every
/// storage backend (MongoDB only with ALERT_NOTIFICATION_TEST_MONGO_URI).
module redis_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array, replicate;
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
  auto c = new AnsContainer(loadAnsConfig(o, "/nonexistent"), storage, clock !is null ? clock : new ManualClock(nowStdTime()));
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

/// Catalog: "small" (1 MB, aws/azure, backups, 2 bindings), "ha" (64 MB, HA, persistence).
private void setUpCatalog(AnsContainer c, Caller caller) {
  c.ports.plans.create(createCommand(t, caller, "small", PlanInput("Small", "", "small-1m", "basic", "available",
      ["aws", "AZURE", "aws"], 1, 100, 2, false, false, 7)));
  c.ports.plans.create(createCommand(t, caller, "ha", PlanInput("HA 64 MB", "", "HA-64M", "premium", "available",
      ["aws", "gcp"], 64, 1000, 10, true, true, 35)));
}

private ServiceInstance addInstance(AnsContainer c, Caller caller, string id, string plan = "small",
  string policy = "allkeys-lru", string hyperscaler = "aws") {
  InstanceInput i;
  i.name = id;
  i.planId = plan;
  i.hyperscaler = hyperscaler;
  i.region = "eu10";
  i.maxMemoryPolicy = policy;
  return c.ports.instances.create(createCommand(t, caller, id, i));
}

private CacheEntry setKey(AnsContainer c, Caller caller, string instance, string key, string value, long ttl = 0,
  string type = "string") {
  return c.ports.cacheEntries.create(createCommand(t, caller, "", CacheEntryInput(instance, key, type, value, ttl)));
}

/// Provision → bind → keys → backup → restore → deprovision, on any storage.
private void redisFlow(AnsContainer c) {
  auto operator = as("otto", "Provision");
  auto developer = as("dev", "Operate");
  setUpCatalog(c, as("mia", "Configure"));
  auto plan = c.ports.plans.get(t, PlanId("small"), system);
  assert(plan.code == "SMALL-1M" && plan.hyperscalers == ["aws", "azure"], "normalized plan");

  auto i = addInstance(c, operator, "cache");
  assert(i.status == InstanceStatus.provisioning && i.memoryMb == 1 && i.maxConnections == 100, "plan defaults");
  assert(i.host.startsWith("cache.") && i.host.canFind(".eu10.redis.aws.") && i.port == 6380);
  assert(failsWith(AnsErrorKind.ruleViolation, () { setKey(c, developer, "cache", "k", "v"); }), "not running yet");
  auto hk = c.ports.housekeeping.run(t, UserId("system"));
  assert(hk.completedOperations == 1);
  i = c.ports.instances.get(t, InstanceId("cache"), system);
  assert(i.status == InstanceStatus.active && i.provisionedAt > 0);

  // bindings with generated credentials
  auto b = c.ports.bindings.create(createCommand(t, developer, "web", BindingInput("cache", "web", "Shop", "", "")));
  assert(b.username == "web" && b.password.length >= 32);
  auto creds = c.ports.bindings.credentials(t, BindingId("web"), developer);
  assert(creds.password == b.password && creds.uri == "rediss://web:" ~ b.password ~ "@" ~ i.host ~ ":6380");
  auto rotated = c.ports.bindings.rotate(t, BindingId("web"), developer);
  assert(rotated.password != b.password);

  // keys, lookups, a JSON hash
  setKey(c, developer, "cache", "session:1", `{"user":"ada"}`, 0, "hash");
  setKey(c, developer, "cache", "counter", "42");
  assert(c.ports.cacheEntries.lookup(t, InstanceId("cache"), "counter", developer).value == "42");
  assert(failsWith(AnsErrorKind.notFound, () { c.ports.cacheEntries.lookup(t, InstanceId("cache"), "nope", developer); }));
  i = c.ports.instances.get(t, InstanceId("cache"), system);
  assert(i.hits == 1 && i.misses == 1 && i.hitRatePercent == 50);

  // backup, change the data, restore
  c.ports.backups.create(createCommand(t, developer, "b1", BackupInput("cache", "before")));
  assert(c.ports.housekeeping.run(t, UserId("system")).backupsTaken == 1);
  auto backup = c.ports.backups.get(t, BackupId("b1"), system);
  assert(backup.isCompleted && backup.keyCount == 2 && backup.expiresAt > backup.completedAt);
  c.ports.instances.flush(t, InstanceId("cache"), operator);
  setKey(c, developer, "cache", "other", "x");
  c.ports.backups.restore(t, BackupId("b1"), developer);
  auto keys = c.ports.cacheEntries.list(t, developer).map!(e => e.key).array.sort.array;
  assert(keys == ["counter", "session:1"], keys.to!string);

  // deprovision: bindings first
  c.ports.instances.setStatus(t, InstanceId("cache"), "stopped", "maintenance", developer);
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.instances.setStatus(t, InstanceId("cache"), "deleting", "", operator);
    }), "active binding");
  c.ports.bindings.revoke(t, BindingId("web"), developer);
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.bindings.credentials(t, BindingId("web"), developer); }));
  c.ports.instances.setStatus(t, InstanceId("cache"), "deleting", "", operator);
  c.ports.housekeeping.run(t, UserId("system"));
  assert(c.ports.instances.get(t, InstanceId("cache"), system).isDeleted);
  // the name is free again once deleted
  InstanceInput again;
  again.name = "cache";
  again.planId = "small";
  again.region = "eu10";
  assert(c.ports.instances.create(createCommand(t, operator, "cache-again", again)).name == "cache");
}

unittest {
  redisFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-rds-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  redisFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  redisFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  auto backup = other.ports.backups.get(t, BackupId("b1"), system);
  assert(backup.keyCount == 2 && backup.restoredAt > 0 && snapshotKeys(backup.snapshot).length == 2);
  assert(other.ports.instances.get(t, InstanceId("cache"), system).maxMemoryPolicy == MaxMemoryPolicy.allkeysLru);

  auto mongoUri = () @trusted { return environment.get("ALERT_NOTIFICATION_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_alert_notification_test_" ~ randomUUID.toString[0 .. 8];
    redisFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Catalog and instance rules: codes, plan limits, deprecation, updates, downgrade, removal.
unittest {
  auto c = newContainer();
  setUpCatalog(c, system);
  auto operator = as("otto", "Provision");
  assert(failsWith(AnsErrorKind.conflict, () {
      c.ports.plans.create(createCommand(t, system, "dup", PlanInput("Dup", "", "small-1m", "basic", "available",
        ["aws"], 1, 10, 1, false, false, 0)));
    }), "codes are unique");
  assert(failsWith(AnsErrorKind.ruleViolation, () { addInstance(c, operator, "x", "small", "allkeys-lru", "gcp"); }),
    "hyperscaler of the plan");
  InstanceInput big;
  big.name = "big";
  big.planId = "small";
  big.region = "eu10";
  big.memoryMb = 2;
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.instances.create(createCommand(t, operator, "big", big)); }));
  big.memoryMb = 0;
  big.haEnabled = true;
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.instances.create(createCommand(t, operator, "big", big)); }));
  big.region = "EU 10";
  big.haEnabled = false;
  assert(failsWith(AnsErrorKind.invalid, () { c.ports.instances.create(createCommand(t, operator, "big", big)); }));

  addInstance(c, operator, "ha", "ha", "noeviction");
  InstanceInput same;
  same.name = "ha";
  same.planId = "ha";
  same.region = "eu10";
  assert(failsWith(AnsErrorKind.conflict, () { c.ports.instances.create(createCommand(t, operator, "ha3", same)); }),
    "names are unique");
  // busy while provisioning
  InstanceInput change;
  change.memoryMb = 32;
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.instances.update(updateCommand(t, operator, "ha", change, "memoryMb"));
    }));
  c.ports.housekeeping.run(t, UserId("system"));
  // an active instance updates (broker), name / region are fixed, no downgrade
  auto updated = c.ports.instances.update(updateCommand(t, operator, "ha", change, "memoryMb"));
  assert(updated.status == InstanceStatus.updating && updated.memoryMb == 32 && updated.statusMessage.canFind("memoryMb"));
  c.ports.housekeeping.run(t, UserId("system"));
  change.maxMemoryPolicy = "volatile-ttl";
  assert(c.ports.instances.update(updateCommand(t, operator, "ha", change, "maxMemoryPolicy")).status
      == InstanceStatus.active, "a policy change needs no broker");
  change.region = "us10";
  assert(failsWith(AnsErrorKind.invalid, () { c.ports.instances.update(updateCommand(t, operator, "ha", change, "region")); }));
  change.redisVersion = "6.2";
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.instances.update(updateCommand(t, operator, "ha", change, "redisVersion"));
    }));
  // the plan cannot shrink below its instances, nor be deleted while used
  PlanInput shrink;
  shrink.memoryMb = 16;
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.plans.update(updateCommand(t, system, "ha", shrink, "memoryMb"));
    }));
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.plans.remove(t, PlanId("ha"), system); }));
  // deprecated plans keep their instances but take no new ones
  c.ports.plans.setStatus(t, PlanId("ha"), "deprecated", system);
  assert(failsWith(AnsErrorKind.ruleViolation, () { addInstance(c, operator, "ha4", "ha"); }));
  change.maxMemoryPolicy = "allkeys-lfu";
  c.ports.instances.update(updateCommand(t, operator, "ha", change, "maxMemoryPolicy"));
  // removal needs a stopped, failed or deleted instance
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.instances.remove(t, InstanceId("ha"), operator); }));
  c.ports.instances.setStatus(t, InstanceId("ha"), "stopped", "", operator);
  c.ports.instances.remove(t, InstanceId("ha"), operator);
  addInstance(c, operator, "fresh");
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.instances.setStatus(t, InstanceId("fresh"), "stopped", "", operator);
    }), "provisioning cannot stop");
}

/// Cache entries: TTL, unique keys, value shapes, eviction by policy, binding limits, access rules.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpCatalog(c, system);
  addInstance(c, system, "lru", "small", "allkeys-lru");
  addInstance(c, system, "strict", "small", "noeviction");
  addInstance(c, system, "ttl", "small", "volatile-ttl");
  c.ports.housekeeping.run(t, UserId("system"));
  auto dev = as("dev", "Operate");
  auto big = "x".replicate(400 * 1024); // three of them fill 1 MB

  setKey(c, dev, "lru", "a", big);
  setKey(c, dev, "lru", "b", big);
  clock.advance(1);
  c.ports.cacheEntries.lookup(t, InstanceId("lru"), "a", dev); // a is recently used
  clock.advance(1);
  setKey(c, dev, "lru", "c", big);
  auto lruKeys = c.ports.cacheEntries.list(t, dev).filter!(e => e.instanceId == InstanceId("lru")).map!(e => e.key).array;
  assert(lruKeys.sort.array == ["a", "c"], lruKeys.to!string);
  assert(c.ports.instances.get(t, InstanceId("lru"), system).evictedKeys == 1);
  assert(c.audit.types.canFind("cacheEntry.evicted"));

  setKey(c, dev, "strict", "a", big);
  setKey(c, dev, "strict", "b", big);
  assert(failsWith(AnsErrorKind.ruleViolation, () { setKey(c, dev, "strict", "c", big); }), "noeviction: OOM");

  setKey(c, dev, "ttl", "persistent", big);
  setKey(c, dev, "ttl", "long", big, 600);
  assert(failsWith(AnsErrorKind.ruleViolation, () { setKey(c, dev, "ttl", "c", big.replicate(2)); }),
    "only volatile keys are candidates");
  setKey(c, dev, "ttl", "short", "v", 5);
  assert(failsWith(AnsErrorKind.conflict, () { setKey(c, dev, "ttl", "short", "w"); }), "keys are unique");
  clock.advance(6);
  assert(failsWith(AnsErrorKind.notFound, () { c.ports.cacheEntries.lookup(t, InstanceId("ttl"), "short", dev); }),
    "expired");
  setKey(c, dev, "ttl", "short", "again"); // an expired key is gone
  clock.advance(600);
  auto hk = c.ports.housekeeping.run(t, UserId("system"));
  assert(hk.expiredKeys == 1, resultJson(hk).toString);
  assert(c.ports.instances.get(t, InstanceId("ttl"), system).expiredKeys == 2);

  assert(failsWith(AnsErrorKind.invalid, () { setKey(c, dev, "lru", "h", "not json", 0, "hash"); }));
  assert(failsWith(AnsErrorKind.invalid, () { setKey(c, dev, "lru", "bad key", "v"); }));
  // Read does not see data
  assert(c.ports.cacheEntries.list(t, as("vic", "Read")).length == 0);
  assert(failsWith(AnsErrorKind.forbidden, () { setKey(c, as("vic", "Read"), "lru", "k", "v"); }));

  // binding limit of the plan (2)
  foreach (n; ["one", "two"])
    c.ports.bindings.create(createCommand(t, dev, n, BindingInput("lru", n, "App", "", "")));
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.bindings.create(createCommand(t, dev, "three", BindingInput("lru", "three", "App", "", "")));
    }));
  c.ports.bindings.revoke(t, BindingId("one"), dev);
  c.ports.bindings.create(createCommand(t, dev, "three", BindingInput("lru", "three", "App", "", "")));
  assert(failsWith(AnsErrorKind.ruleViolation, () {
      c.ports.bindings.create(createCommand(t, dev, "past", BindingInput("strict", "past", "App", "", "2020-01-01")));
    }));

  // access rules: canonical CIDR, unique per instance, the decision
  auto op = as("otto", "Provision");
  c.ports.accessRules.create(createCommand(t, op, "corp", AccessRuleInput("lru", " 10.0.0.0/8", "allow", 100, "", "")));
  c.ports.accessRules.create(createCommand(t, op, "lab", AccessRuleInput("lru", "10.66.0.0/16", "deny", 50, "", "")));
  assert(failsWith(AnsErrorKind.conflict, () {
      c.ports.accessRules.create(createCommand(t, op, "dup", AccessRuleInput("lru", "10.0.0.0/8", "deny", 1, "", "")));
    }));
  assert(failsWith(AnsErrorKind.invalid, () {
      c.ports.accessRules.create(createCommand(t, op, "bad", AccessRuleInput("lru", "10.0.0.1/8", "allow", 1, "", "")));
    }));
  auto viewer = as("vic", "Read");
  assert(c.ports.accessRules.check(t, InstanceId("lru"), "10.1.1.1", viewer).allowed);
  assert(!c.ports.accessRules.check(t, InstanceId("lru"), "10.66.1.1", viewer).allowed);
  assert(c.ports.accessRules.check(t, InstanceId("lru"), "8.8.8.8", viewer).reason == "allowList");
  assert(c.ports.accessRules.check(t, InstanceId("strict"), "8.8.8.8", viewer).reason == "open");
}

/// Scopes: Read reads, Operate works with data and bindings, Provision instances, Configure the catalog.
unittest {
  auto c = newContainer();
  setUpCatalog(c, system);
  auto viewer = as("vic", "Read");
  auto dev = as("dev", "Operate");
  auto op = as("otto", "Provision");
  assert(c.ports.plans.list(t, viewer).length == 2);
  assert(failsWith(AnsErrorKind.forbidden, () { addInstance(c, dev, "i0"); }), "provisioning needs Provision");
  addInstance(c, op, "i1");
  c.ports.housekeeping.run(t, UserId("system"));
  assert(failsWith(AnsErrorKind.forbidden, () {
      c.ports.plans.setStatus(t, PlanId("small"), "deprecated", op);
    }), "the catalog needs Configure");
  c.ports.instances.setStatus(t, InstanceId("i1"), "stopped", "", dev);
  assert(failsWith(AnsErrorKind.forbidden, () {
      c.ports.instances.setStatus(t, InstanceId("i1"), "deleting", "", dev);
    }), "deprovisioning needs Provision");
  assert(failsWith(AnsErrorKind.forbidden, () {
      c.ports.instances.setStatus(t, InstanceId("i1"), "active", "", viewer);
    }));
  c.ports.instances.setStatus(t, InstanceId("i1"), "active", "", dev);
  assert(failsWith(AnsErrorKind.forbidden, () { c.ports.instances.flush(t, InstanceId("i1"), dev); }));
  c.ports.bindings.create(createCommand(t, dev, "b", BindingInput("i1", "b", "App", "", "")));
  assert(failsWith(AnsErrorKind.forbidden, () { c.ports.bindings.credentials(t, BindingId("b"), viewer); }));
  assert(c.ports.bindings.list(t, viewer).length == 1, "bindings are visible without credentials");
  assert(c.audit.types.canFind("instance.stopped"));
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
  r.roles = ["PlatformOperator"];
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
  assert(ok.scopes == ["Read", "Operate", "Provision"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "pia" && ctx.hasScope("Provision"));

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
  assert(failsWith(AnsErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Developer"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpCatalog(c, Caller.system);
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

  auto instance = Json(["name": Json("cache"), "planId": Json("small"), "hyperscaler": Json("azure"),
      "region": Json("westeurope"), "maxMemoryPolicy": Json("allkeysLru"), "status": Json("active"),
      "timeoutSeconds": Json("300")]);
  assert(status(() { c.engine.create(viewer, "ServiceInstances", instance); }) == 403);
  RequestContext operator = viewer;
  operator.userId = "otto";
  operator.scopes = ["Read", "Operate", "Provision"];
  auto row = c.engine.create(operator, "ServiceInstances", instance);
  assert(row["status"].get!string == "provisioning", "status is computed");
  assert(row["planName"].get!string == "Small" && row["maxMemoryPolicy"].get!string == "allkeys-lru");
  assert(row["timeoutSeconds"].get!long == 300 && row["port"].get!long == 6380 && row["memoryUsagePercent"].get!long == 0);
  auto id = row["id"].get!string;
  assert(status(() { c.engine.create(operator, "ServicePlans", Json(["name": Json("X"), "code": Json("X"),
        "hyperscalers": Json([Json("aws")])])); }) == 403);
  assert(status(() { c.engine.query(operator, "Users", null); }) == 403);
  assert(status(() { c.engine.create(operator, "ServiceInstances", Json(["name": Json("x"), "planId": Json("small"),
        "region": Json("eu10"), "memoryMb": Json("lots")])); }) == 400);
  // immutable properties are ignored on PATCH (OData engine), the rest applies
  c.engine.invoke(operator, "SetInstanceStatus", Json(["id": Json(id), "status": Json("active")]));
  auto patched = c.engine.update(operator, "ServiceInstances", id, Json(["region": Json("us10"),
      "notifyKeyspaceEvents": Json(true)]));
  assert(patched["region"].get!string == "westeurope" && patched["notifyKeyspaceEvents"].get!bool);

  // bindings: no password in rows; credentials by action only
  auto binding = c.engine.create(operator, "ServiceBindings", Json(["instanceId": Json(id), "name": Json("api"),
      "appName": Json("API")]));
  assert("password" !in binding.get!(Json[string]) && binding["usable"].get!bool);
  assert(status(() { c.engine.invoke(viewer, "ShowBindingCredentials", Json(["id": binding["id"]])); }) == 403);
  auto creds = c.engine.invoke(operator, "ShowBindingCredentials", Json(["id": binding["id"]]));
  assert(creds["uri"].get!string.startsWith("rediss://api:") && creds["port"].get!long == 6380);
  assert(c.audit.types.canFind("binding.credentialsRead"));

  // keys: Operate only
  c.engine.create(operator, "CacheEntries", Json(["instanceId": Json(id), "key": Json("user:1"),
      "entryType": Json("hash"), "value": Json(`{"name":"Ada"}`), "ttlSeconds": Json(60)]));
  assert(status(() { c.engine.query(viewer, "CacheEntries", null); }) == 403);
  auto hit = c.engine.invoke(operator, "LookupKey", Json(["instanceId": Json(id), "key": Json("user:1")]));
  assert(hit["hits"].get!long == 1 && hit["remainingSeconds"].get!long == 60 && hit["value"].get!string == `{"name":"Ada"}`);
  auto read = c.engine.read(viewer, "ServiceInstances", id);
  assert(read["keyCount"].get!long == 1 && read["hitRatePercent"].get!long == 100 && read["bindingCount"].get!long == 1);
  auto decision = c.engine.invoke(viewer, "CheckAccess", Json(["instanceId": Json(id), "address": Json("1.2.3.4")]));
  assert(decision["allowed"].get!bool && decision["reason"].get!string == "open");
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["activeInstances"].get!long == 1 && stats["cacheEntries"].get!long == 1 && stats["hitRatePercent"].get!long == 100);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "ServiceInstances", instance);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Provision'", e.msg);
  try {
    c.engine.read(viewer, "Backups", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Sicherung 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.invoke(operator, "SetInstanceStatus", Json(["id": Json(id), "status": Json("provisioning")]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg.startsWith("Service-Instanz 'cache' kann nicht von 'active'"), e.msg);
}

/// Housekeeping: scheduled backups, backup expiry, removal of deleted instances and revoked bindings, log retention.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpCatalog(c, system);
  InstanceInput i;
  i.name = "nightly";
  i.planId = "small";
  i.region = "eu10";
  i.backupEnabled = true;
  i.backupIntervalHours = 24;
  i.backupRetentionDays = 2;
  c.ports.instances.create(createCommand(t, system, "nightly", i));
  addInstance(c, system, "old");
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.completedOperations == 2 && r.backupsTaken == 0, resultJson(r).toString);
  c.ports.bindings.create(createCommand(t, system, "gone", BindingInput("nightly", "gone", "App", "", "")));
  c.ports.bindings.revoke(t, BindingId("gone"), system);
  c.ports.instances.setStatus(t, InstanceId("old"), "deleting", "", system);

  clock.advance(25 * 3600);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.backupsTaken == 1 && r.completedOperations == 1, resultJson(r).toString);
  auto scheduled = c.ports.backups.list(t, system);
  assert(scheduled.length == 1 && scheduled[0].kind == BackupKind.scheduled);
  assert(c.ports.housekeeping.run(t, UserId("system")).backupsTaken == 0, "not before the next interval");

  clock.advance(40 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredBackups >= 1 && r.removedInstances == 1 && r.removedBindings == 1 && r.logEntries > 0,
    resultJson(r).toString);
  assert(c.ports.instances.list(t, system).length == 1 && c.ports.bindings.list(t, system).length == 0);
  assert(c.audit.types.canFind("instance.removed") && c.audit.types.canFind("housekeeping.done"));
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.plans == 4 && r.instances == 4 && r.bindings == 4 && r.accessRules == 4, resultJson(r).toString);
  assert(r.cacheEntries == 9 && r.backups == 1);
  assert(failsWith(AnsErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  with (c.ports) {
    assert(instances.get(t, InstanceId("session-store"), system).status == InstanceStatus.active);
    assert(instances.get(t, InstanceId("analytics"), system).status == InstanceStatus.stopped);
    assert(instances.get(t, InstanceId("edge-cache"), system).status == InstanceStatus.provisioning);
    assert(bindings.get(t, BindingId("old-importer"), system).status == BindingStatus.revoked);
    assert(backups.get(t, BackupId("session-nightly"), system).keyCount == 3);
    assert(!accessRules.check(t, InstanceId("session-store"), "10.66.0.9", system).allowed);
  }
  auto s = c.ports.statistics.compute(t);
  assert(s.availablePlans == 3 && s.activeInstances == 2 && s.pendingInstances == 1 && s.stoppedInstances == 1,
    statisticsRow(s).toString);
  assert(s.activeBindings == 3 && s.expiringBindings == 1 && s.cacheEntries == 9 && s.hitRatePercent == 80,
    statisticsRow(s).toString);
  auto caps = capabilitiesJson("memory", "jwt", AnsPolicy.init);
  assert(caps["hyperscalers"].length == 4 && caps["builtInRoles"].length == 5);
}
