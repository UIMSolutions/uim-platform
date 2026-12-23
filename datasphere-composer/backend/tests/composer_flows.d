/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: the composition model
/// (validation, references, cascades), ingestion, the check, composition runs
/// and customer profiles, tenants (onboarding, plan quotas, suspension,
/// offboarding), the scopes (Read / Compose / Configure / Admin), the built-in
/// login (users, roles, profile, password, locks), the OData engine with scope
/// enforcement, notifications, the central search, demo content,
/// housekeeping and every storage backend (MongoDB only with
/// DATASPHERE_COMPOSER_TEST_MONGO_URI).
module backend.tests.datasphere_composer_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.datasphere_composer;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private ComposerContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new ComposerContainer(loadComposerConfig(o, "/nonexistent"), storage,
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

private ProviderInput provider(string name, string status = "active") {
  ProviderInput i;
  i.name = name;
  i.status = status;
  return i;
}

private ProductInput product(string providerId, string name) {
  ProductInput i;
  i.providerId = providerId;
  i.name = name;
  i.schema = `[{"name":"Id","required":true},{"name":"Mail"},{"name":"First"},{"name":"Last"},{"name":"Phone"}]`;
  return i;
}

private RuleInput rule(string name, string[] attributes...) {
  RuleInput i;
  i.name = name;
  i.identifierAttributes = attributes.dup;
  return i;
}

private ConfigInput config(string productId, string rank = "medium") {
  ConfigInput i;
  i.dataProductId = productId;
  i.qualityRank = rank;
  return i;
}

private MappingInput mapping(string configId, string source, string target, string transformation = "none") {
  MappingInput i;
  i.configId = configId;
  i.sourceAttributeName = source;
  i.targetAttributeName = target;
  i.transformation = transformation;
  return i;
}

private IngestResult ingest(ComposerContainer c, string productId, string records, Caller caller = Caller.system) {
  IngestRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.dataProductId = productId;
  r.records = records;
  r.externalIdAttribute = "Id";
  return c.ports.records.ingest(r);
}

private StartRunRequest runOf(Caller caller, string name = "") {
  StartRunRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.name = name;
  return r;
}

private string[] codes(Finding[] findings) {
  return findings.map!(f => f.code).array;
}

/// Model a composition, ingest records, run it, delete a data product — on any storage.
private void composeFlow(ComposerContainer c) {
  auto mia = as("mia", "Configure");
  with (c.ports) {
    providers.create(createCommand(t, mia, "crm", provider("CRM")));
    providers.create(createCommand(t, mia, "shop", provider("Shop")));
    products.create(createCommand(t, mia, "contacts", product("crm", "Contacts")));
    products.create(createCommand(t, mia, "buyers", product("shop", "Buyers")));
    assert(codes(compose.check(t, null, mia)).canFind("noRules"));
    rules.create(createCommand(t, mia, "mail", rule("E-mail", "email")));
    configs.create(createCommand(t, mia, "contacts-cfg", config("contacts", "high")));
    configs.create(createCommand(t, mia, "buyers-cfg", config("buyers", "low")));
    assert(configs.get(t, DataSourceConfigId("contacts-cfg"), mia).providerId.value == "crm", "the provider follows");
    assert(configs.get(t, DataSourceConfigId("contacts-cfg"), mia).name == "Contacts", "the name defaults");
    foreach (cfg; ["contacts-cfg", "buyers-cfg"]) {
      mappings.create(createCommand(t, mia, "", mapping(cfg, "Mail", "email", "lower")));
      mappings.create(createCommand(t, mia, "", mapping(cfg, "First", "firstName")));
      mappings.create(createCommand(t, mia, "", mapping(cfg, "Last", "lastName")));
    }
    assert(mappings.list(t, mia).filter!(m => m.configId.value == "contacts-cfg").map!(m => m.sortOrder).array == [10, 20, 30]);
    // failed run: nothing ingested yet → warnings only, but no records
    assert(codes(compose.check(t, null, mia)).count!(x => x == "emptyProduct") == 2);
    ingest(c, "contacts", `[{"Id":"c1","Mail":"Ada@Example.com","First":"Ada","Last":"Lovelace"},`
      ~ `{"Id":"c2","Mail":"bob@example.com","First":"Bob"}]`);
    ingest(c, "buyers", `[{"Id":"b1","Mail":"ada@example.com","First":"A."},{"Id":"b2","Mail":"cy@example.com"}]`);
    assert(records.countsByProduct(t) == ["contacts": size_t(2), "buyers": size_t(2)]);
    assert(records.list(t, mia).filter!(r => r.externalId == "c1").array.length == 1, "the external id of the key attribute");
    assert(compose.check(t, null, mia).length == 0, compose.check(t, null, mia).to!string);

    auto run = compose.start(runOf(as("otto", "Compose"), "first"));
    assert(run.succeeded && run.totalInputRecords == 4 && run.processedRecords == 4 && run.createdProfiles == 3, run.to!string);
    assert(run.mergedProfiles == 1 && run.matches == 1 && run.mergeRatePercent == 25 && run.createdBy.value == "otto");
    auto composed = profiles.list(t, as("vic", "Read"));
    assert(composed.length == 3);
    auto ada = composed.filter!(p => p.email == "ada@example.com").array[0];
    assert(ada.firstName == "Ada" && ada.fullName == "Ada Lovelace" && ada.mergedRecords == 2 && ada.runId == run.id.value,
      "the high quality source survives");
    assert(ada.sourceProductIds == ["buyers", "contacts"] && ada.tenantId == t);
    assert(compose.list(t, mia)[0].id == run.id);

    // a second run replaces the profiles
    ingest(c, "buyers", `[{"Id":"b3","Mail":"bob@example.com","First":"Robert"}]`);
    auto second = compose.start(runOf(mia));
    assert(second.createdProfiles == 3 && second.mergedProfiles == 2 && profiles.list(t, mia).length == 3);
    assert(compose.list(t, mia).map!(r => r.id.value).array == [second.id.value, run.id.value], [second.id.value, run.id.value].to!string ~ compose.list(t, mia).map!(r => r.id.value).array.to!string);

    // a known external id replaces its record (same id); the last one of a call wins
    auto bob = records.list(t, mia).filter!(e => e.externalId == "b3").array;
    assert(bob.length == 1);
    assert(ingest(c, "buyers", `[{"Id":"b3","Mail":"robert@example.com"},{"Id":"b3","Mail":"rob@example.com"},{"Mail":"x@example.com"}]`)
        .records == 2, "one replaced record and one without a key");
    auto buyers = records.list(t, mia).filter!(e => e.dataProductId.value == "buyers").array;
    assert(buyers.length == 4, buyers.length.to!string);
    auto replaced = buyers.filter!(e => e.externalId == "b3").array;
    assert(replaced.length == 1 && replaced[0].id == bob[0].id && replaced[0].attributes.canFind("rob@example.com")
        && replaced[0].createdAt == bob[0].createdAt, "replaced in place");

    // deleting a data product deletes its configuration, mappings and records
    products.remove(t, DataProductId("buyers"), mia);
    assert(configs.list(t, mia).length == 1 && mappings.list(t, mia).length == 3 && records.list(t, mia).length == 2);
    assert(failsWith(ComposerErrorKind.ruleViolation, () { providers.remove(t, DataProviderId("crm"), mia); }), "in use");
    providers.remove(t, DataProviderId("shop"), mia);
  }
}

unittest {
  auto c = newContainer();
  composeFlow(c);
  foreach (e; ["provider.created", "product.created", "rule.created", "config.created", "mapping.created", "record.ingested",
      "run.completed", "product.deleted"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-datasphere-composer-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  composeFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  composeFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.providers.list(t, system).length == 1 && other.ports.profiles.list(t, system).length == 3);
  assert(other.ports.compose.list(t, system)[0].findings.length == 0);

  auto mongoUri = () @trusted { return environment.get("DATASPHERE_COMPOSER_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_datasphere_composer_test_" ~ randomUUID.toString[0 .. 8];
    composeFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Rules of the model: names, references, one configuration per product, mappings, records, ingestion.
unittest {
  auto c = newContainer();
  with (c.ports) {
    providers.create(createCommand(t, system, "s4", provider("S/4")));
    assert(failsWith(ComposerErrorKind.conflict, () { providers.create(createCommand(t, system, "s4b", provider("s/4"))); }));
    assert(failsWith(ComposerErrorKind.conflict, () { providers.create(createCommand(t, system, "s4", provider("Other"))); }));
    assert(failsWith(ComposerErrorKind.notFound, () { products.create(createCommand(t, system, "x", product("nope", "X"))); }));
    products.create(createCommand(t, system, "bp", product("s4", "BP")));
    ProductInput move;
    move.providerId = "other";
    assert(failsWith(ComposerErrorKind.invalid, () { products.update(updateCommand(t, system, "bp", move, "providerId")); }),
      "the provider of a data product is fixed");
    auto bad = product("s4", "Bad");
    bad.schema = `{"a":1}`;
    assert(failsWith(ComposerErrorKind.invalid, () { products.create(createCommand(t, system, "bad", bad)); }));
    configs.create(createCommand(t, system, "c1", config("bp")));
    assert(failsWith(ComposerErrorKind.conflict, () { configs.create(createCommand(t, system, "c2", config("bp"))); }),
      "one configuration per data product");
    mappings.create(createCommand(t, system, "m1", mapping("c1", "Mail", "email")));
    assert(failsWith(ComposerErrorKind.conflict, () { mappings.create(createCommand(t, system, "m2", mapping("c1", "mail", "email"))); }));
    assert(failsWith(ComposerErrorKind.invalid, () { mappings.create(createCommand(t, system, "m3", mapping("c1", "X", "salary"))); }));
    auto r = rule("Both", "email");
    r.preventMerge = true;
    assert(failsWith(ComposerErrorKind.invalid, () { rules.create(createCommand(t, system, "r", r)); }));
    RecordInput rec;
    rec.dataProductId = "bp";
    rec.attributes = `[1]`;
    assert(failsWith(ComposerErrorKind.invalid, () { records.create(createCommand(t, system, "", rec)); }));
    rec.attributes = `{"Mail":"x@y.z"}`;
    assert(records.create(createCommand(t, system, "r1", rec)).values["Mail"] == "x@y.z");
    assert(failsWith(ComposerErrorKind.invalid, () { ingest(c, "bp", `{"a":1}`); }));
    assert(failsWith(ComposerErrorKind.invalid, () { ingest(c, "bp", `[1, 2]`); }));
    assert(failsWith(ComposerErrorKind.notFound, () { ingest(c, "nope", `[]`); }));
    assert(ingest(c, "bp", `[]`).records == 0);
    configs.remove(t, DataSourceConfigId("c1"), system);
    assert(mappings.list(t, system).length == 0, "the mappings go with the configuration");
  }
}

/// A failed run keeps the profiles; selected data products; disabled rules per source.
unittest {
  auto c = newContainer();
  composeFlow(c);
  with (c.ports) {
    auto before = profiles.list(t, system).length;
    RuleInput off;
    off.active = false;
    rules.update(updateCommand(t, system, "mail", off, "active"));
    auto failed = compose.start(runOf(system));
    assert(!failed.succeeded && failed.errors == 1 && codes(failed.findings) == ["noRules"] && failed.createdProfiles == 0);
    assert(profiles.list(t, system).length == before, "a failed run leaves the profiles");
    auto notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes[0].kind == "runFailed" && notes[0].targetId == failed.id.value, notes.map!(n => n.kind).array.to!string);
    off.active = true;
    rules.update(updateCommand(t, system, "mail", off, "active"));
    StartRunRequest r = runOf(system);
    r.dataProductIds = ["nope"];
    assert(codes(compose.start(r).findings).canFind("unknownProduct"));
    ConfigInput disable;
    disable.disabledRuleIds = ["mail"];
    configs.update(updateCommand(t, system, "contacts-cfg", disable, "disabledRuleIds"));
    auto run = compose.start(runOf(system));
    assert(run.succeeded && run.mergedProfiles == 0 && run.createdProfiles == 2, run.to!string);
  }
}

/// Scopes: Read sees, Compose runs, Configure maintains, Admin administers.
unittest {
  auto c = newContainer();
  composeFlow(c);
  with (c.ports) {
    auto viewer = as("vic", "Read"), operator = as("otto", "Compose"), modeler = as("mia", "Configure");
    assert(providers.list(t, viewer).length == 1 && profiles.list(t, viewer).length == 3);
    assert(failsWith(ComposerErrorKind.forbidden, () { compose.start(runOf(viewer)); }));
    assert(failsWith(ComposerErrorKind.forbidden, () { providers.create(createCommand(t, operator, "p", provider("P"))); }));
    assert(failsWith(ComposerErrorKind.forbidden, () { ingest(c, "contacts", `[]`, operator); }));
    auto run = compose.start(runOf(operator));
    assert(failsWith(ComposerErrorKind.forbidden, () { compose.remove(t, run.id, operator); }));
    compose.remove(t, run.id, modeler);
    auto p = profiles.list(t, viewer)[0];
    assert(failsWith(ComposerErrorKind.forbidden, () { profiles.remove(t, p.id, operator); }));
    profiles.remove(t, p.id, modeler);
    assert(failsWith(ComposerErrorKind.notFound, () { profiles.get(t, p.id, viewer); }));
  }
}

/// Multi tenancy: onboarding, plan quotas, suspension and offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto providerTenant = TenantId("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    TenantInput i;
    i.name = "ACME";
    i.plan = "free";
    i.adminPassword = "acme admin password";
    i.maxDataProducts = 2;
    tenants.create(createCommand(providerTenant, admin, "acme", i));
    assert(failsWith(ComposerErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).dataProducts == 2 && tenants.quotaOf(acme).runsPerDay == 20);
    providers.create(createCommand(acme, system, "s4", provider("S/4")));
    products.create(createCommand(acme, system, "a", product("s4", "A")));
    products.create(createCommand(acme, system, "b", product("s4", "B")));
    assert(failsWith(ComposerErrorKind.ruleViolation, () {
        products.create(createCommand(acme, system, "c", product("s4", "C")));
      }), "quota");
    assert(failsWith(ComposerErrorKind.notFound, () { providers.get(t, DataProviderId("s4"), system); }), "tenants are isolated");
    providers.create(createCommand(t, system, "s4", provider("S/4")));
    assert(providers.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).productQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(providerTenant, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(providerTenant).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(ComposerErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(ComposerErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(providerTenant, TenantEntryId("acme"), admin);
    assert(products.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The daily run quota of a plan.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxRunsPerDay = 2;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto r = runOf(system);
    r.tenantId = TenantId("tiny");
    compose.start(r);
    compose.start(r);
    assert(failsWith(ComposerErrorKind.ruleViolation, () { compose.start(r); }), "runs per day");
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
  r.password = "modeler password";
  r.roles = ["Modeler"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(ComposerErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "modeler password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Compose", "Configure"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Configure"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dana");
  profile.language = "de";
  profile.displayName = "Dana Modeler";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Modeler");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new modeler password";
  assert(failsWith(ComposerErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "modeler password";
  pw.newPassword = "modeler password";
  assert(failsWith(ComposerErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      ComposerErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new modeler password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new modeler password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(ComposerErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new modeler password";
  assert(failsWith(ComposerErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(ComposerErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(ComposerErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(ComposerErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Modeler"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Compose"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Compose"), role.scopes.to!string);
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
  RequestContext modeler = viewer;
  modeler.userId = "mia";
  modeler.scopes = ["Read", "Compose", "Configure"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("s4"), "name": Json("S/4HANA"), "systemType": Json("s4hanaCloud")]);
  assert(status(() { c.engine.create(viewer, "Providers", body_); }) == 403);
  auto row = c.engine.create(modeler, "Providers", body_);
  assert(row["dataProductCount"].get!long == 0 && row["status"].get!string == "active", row.toString);
  auto x = c.engine.create(modeler, "Providers", Json(["name": Json("X"), "dataProductCount": Json(7)]));
  assert(x["dataProductCount"].get!long == 0, "computed properties are dropped");
  c.engine.remove(modeler, "Providers", x["id"].get!string);
  assert(status(() { c.engine.create(modeler, "Providers", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  c.engine.create(modeler, "Products", Json(["id": Json("bp"), "providerId": Json("s4"), "name": Json("BP"),
      "schema": Json(`[{"name":"Mail"}]`)]));
  c.engine.create(modeler, "Configs", Json(["id": Json("cfg"), "dataProductId": Json("bp"), "qualityRank": Json("high")]));
  c.engine.create(modeler, "Mappings", Json(["configId": Json("cfg"), "sourceAttributeName": Json("Mail"),
      "targetAttributeName": Json("email")]));
  auto check = c.engine.invoke(viewer, "CheckComposition", Json.emptyObject);
  assert(!check["valid"].get!bool && check["errors"].get!long == 1, check.toString);
  assert(status(() { c.engine.invoke(viewer, "StartRun", Json.emptyObject); }) == 403);
  auto failed = c.engine.invoke(modeler, "StartRun", Json.emptyObject);
  assert(failed["status"].get!string == "failed" && parseJsonString(failed["findings"].get!string).length == 2, failed.toString);
  c.engine.create(modeler, "Rules", Json(["id": Json("mail"), "name": Json("E-mail"), "identifierAttributes": Json([Json("email")]),
      "unique": Json(true)]));
  auto ingested = c.engine.invoke(modeler, "IngestRecords", Json(["dataProductId": Json("bp"),
      "records": Json(`[{"Mail":"a@x.de"},{"Mail":"A@x.de"},{"Mail":"b@x.de"}]`)]));
  assert(ingested["records"].get!long == 3);
  auto run = c.engine.invoke(modeler, "StartRun", Json(["name": Json("nightly")]));
  assert(run["status"].get!string == "completed" && run["createdProfiles"].get!long == 2 && run["startedAt"].type == Json.Type.string,
    run.toString);
  assert(c.engine.query(viewer, "Runs", ["$filter": "status eq 'failed'"]).total == 1);
  auto products = c.engine.query(viewer, "Products", ["$filter": "providerId eq 's4'"]);
  assert(products.total == 1 && products.rows[0]["providerName"].get!string == "S/4HANA" && products.rows[0]["recordCount"].get!long == 3);
  assert(products.rows[0]["configId"].get!string == "cfg");
  assert(c.engine.query(viewer, "Profiles", ["$orderby": "email"]).rows[0]["email"].get!string == "A@x.de", "the newest record survives");
  assert(status(() { c.engine.query(modeler, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["providers"].get!long == 1 && stats["runs"].get!long == 2 && stats["failedRunsLast24h"].get!long == 1
      && stats["profiles"].get!long == 2 && stats["mergedProfiles"].get!long == 1, stats.toString);
  assert(stats["successRatePercent"].get!long == 50 && stats["sourceRecords"].get!long == 3, stats.toString);

  // German messages: findings and errors
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  assert(c.engine.read(viewer, "Runs", failed["id"].get!string)["findings"].get!string.canFind("Vereinheitlichungsregel"));
  try {
    c.engine.create(modeler, "Providers", Json(["name": Json("S/4HANA")]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409, e.msg);
  } catch (ComposerException e) {
    assert(e.kind == ComposerErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (outdated profiles, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  composeFlow(c);
  with (c.ports) {
    auto mia = as("mia", "Configure");
    assert(!notifications.list(t, as("mia", "Read"), "en").any!(n => n.kind == "change" && n.description == "by mia"),
      "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    // the newest changes of others (at most maxChangeNotifications), each with its target
    auto changes = notes.filter!(n => n.kind == "change").array;
    assert(changes.length > 0 && changes.length <= maxChangeNotifications, changes.length.to!string);
    assert(changes.any!(n => n.targetType == "run" && n.description.canFind("mia")), "changes of others");
    clock.advance(60);
    compose.start(runOf(mia));
    assert(!notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "profilesOutdated"));
    clock.advance(60);
    rules.create(createCommand(t, mia, "phone", rule("Phone", "phone")));
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "profilesOutdated"));
    assert(notes.any!(n => n.title == "Unification rule created: Phone"), notes.map!(n => n.title).array.to!string);
    clock.advance(60);
    compose.start(runOf(mia));
    clock.advance(60);
    rules.remove(t, UnificationRuleId("phone"), mia);
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "profilesOutdated"), "deletions count");

    auto hits = search.search(t, "contacts", 10, as("vic", "Read"));
    assert(hits.length >= 2 && hits[0].type == "product" && hits[0].parentId == "crm", hits.map!(x => x.title).array.to!string);
    assert(hits.any!(x => x.type == "config"));
    auto found = search.search(t, "ada@example.com", 10, as("vic", "Read"));
    assert(found[0].type == "profile", found.to!string);
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "contacts", 10, as("vic", "Read")).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping of runs and the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.providers == 3 && r.dataProducts == 3 && r.rules == 3 && r.records == 9 && r.profiles == 5, resultJson(r).toString);
  assert(failsWith(ComposerErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto run = c.ports.compose.list(t, system)[0];
  assert(run.succeeded && run.totalInputRecords == 8 && run.mergedProfiles == 3 && codes(run.findings) == ["providerInactive"],
    run.to!string);
  auto profiles = c.ports.profiles.list(t, system);
  auto anna = profiles.filter!(p => p.email == "anna.schmidt@example.de").array[0];
  assert(anna.firstName == "Anna" && anna.phone == "+49 30 1234567" && anna.company == "Schmidt Consulting"
      && anna.street == "Unter den Linden 5", anna.to!string);
  auto paul = profiles.filter!(p => p.city == "Köln").array[0];
  assert(paul.mergedRecords == 2 && paul.fullName == "Paul Becker", "similar names in the same postal code area");
  auto s = c.ports.statistics.compute(t);
  assert(s.providers == 3 && s.activeProviders == 2 && s.profiles == 5 && s.mergedProfiles == 3 && s.findings == 1, s.to!string);
  assert(s.mergeRatePercent == 37, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4 && caps["profileAttributes"].length == profileAttributes.length, caps.toString);
  // the retention spares the last successful run
  auto old = c.ports.compose.start(runOf(system));
  clock.advance(100 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.runs == 1 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.compose.list(t, system).map!(x => x.id).array == [old.id]);
}
