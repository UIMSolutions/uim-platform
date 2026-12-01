/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: key user adaptation with
/// drafts and versions, layer authorization, personalization isolation, the
/// built-in login, the OData engine with scope enforcement, German messages
/// and every storage backend (MongoDB only with UIFLEX_TEST_MONGO_URI).
module flexibility_flows;

import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath, dirName;
import std.process : environment;
import std.uuid : randomUUID;
import uim.platform.ui_flexibility;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string strongPassword = "correct horse battery";

/// A container over the storage with the built-in login (fast hashing).
private FlxContainer newContainer(StorageSetup storage = StorageSetup.init, Json[string] extra = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["keepInactiveVersions"] = 2;
  o["persistAuditLog"] = true;
  foreach (k, v; extra)
    o[k] = v;
  auto c = new FlxContainer(loadFlxConfig(o, "/nonexistent"), storage, new ManualClock(nowStdTime()));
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

private FlexApplication registerApp(FlxContainer c, string id = "sales") {
  ApplicationInput i;
  i.name = "Sales";
  i.namespace = "my.sales";
  return c.ports.applications.create(createCommand(t, Caller.system, id, i));
}

private FlexChange addChange(FlxContainer c, Caller caller, string layer, string selector = "page--title",
  string app = "sales") {
  ChangeInput i;
  i.applicationId = app;
  i.layer = layer;
  i.changeType = "rename";
  i.selector = selector;
  i.content = `{"newText":"x"}`;
  return c.ports.changes.create(createCommand(t, caller, "", i));
}

/// The key user flow on any storage.
private void keyUserFlow(FlxContainer c) {
  registerApp(c);
  auto keyUser = as("kim", "Adapt");
  auto publisher = as("pat", "Publish");

  // the first CUSTOMER change opens the draft
  auto first = addChange(c, keyUser, "CUSTOMER");
  auto draft = c.ports.versions.draftOf(t, FlexApplicationId("sales"), keyUser, false);
  assert(!draft.isNull && first.versionId == draft.id && draft.versionNumber == 0);
  assert(c.ports.flexData.load(t, FlexApplicationId("sales"), keyUser).changes.length == 0, "nothing active yet");
  auto preview = c.ports.flexData.load(t, FlexApplicationId("sales"), keyUser, true);
  assert(preview.draft && preview.changes.length == 1);

  // only publishers activate
  assert(failsWith(FlxErrorKind.forbidden, () { c.ports.versions.activate(t, draft.id, keyUser); }));
  auto v1 = c.ports.versions.activate(t, draft.id, publisher, "Go-live");
  assert(v1.isActive && v1.versionNumber == 1 && v1.title == "Go-live" && v1.activatedBy == "pat");
  auto served = c.ports.flexData.load(t, FlexApplicationId("sales"), as("eve", "Read"));
  assert(served.changes.length == 1 && served.served.id == v1.id && !served.draft);

  // active content is read only; the next change copies it into a new draft
  ChangeInput patch;
  patch.content = `{"newText":"y"}`;
  assert(failsWith(FlxErrorKind.ruleViolation, () {
      c.ports.changes.update(updateCommand(t, keyUser, first.id.value, patch, "content"));
    }));
  auto second = addChange(c, keyUser, "CUSTOMER", "page--subtitle");
  auto draft2 = c.ports.versions.draftOf(t, FlexApplicationId("sales"), keyUser, false);
  assert(draft2.basedOnVersionId == v1.id && second.versionId == draft2.id);
  assert(c.ports.flexData.load(t, FlexApplicationId("sales"), keyUser, true).changes.length == 2, "copy + new");
  assert(c.ports.flexData.load(t, FlexApplicationId("sales"), keyUser).changes.length == 1, "users still get v1");

  // discard, reopen, activate v2, reactivate v1
  auto discarded = c.ports.versions.discardDraft(t, FlexApplicationId("sales"), keyUser);
  assert(discarded.changes == 2);
  addChange(c, keyUser, "CUSTOMER", "page--footer");
  auto d3 = c.ports.versions.draftOf(t, FlexApplicationId("sales"), keyUser, false);
  auto v2 = c.ports.versions.activate(t, d3.id, publisher);
  assert(v2.versionNumber == 2 && c.ports.versions.get(t, v1.id, publisher).status == FlexVersionStatus.inactive);
  auto again = c.ports.versions.activate(t, v1.id, publisher);
  assert(again.versionNumber == 1 && again.isActive && c.ports.versions.activeOf(t, FlexApplicationId("sales")).id == v1.id);
  assert(failsWith(FlxErrorKind.ruleViolation, () { c.ports.versions.remove(t, v1.id, publisher); }), "active");
  c.ports.versions.remove(t, v2.id, publisher);
  assert(failsWith(FlxErrorKind.notFound, () { c.ports.versions.get(t, v2.id, publisher); }));
}

unittest {
  keyUserFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-flx-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  keyUserFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")));
  keyUserFlow(newContainer(sqlite));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.applications.list(t, Caller.system).length == 1);
  assert(other.ports.versions.list(t, Caller.system).length >= 1);

  auto mongoUri = () @trusted { return environment.get("UIFLEX_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_flx_test_" ~ randomUUID.toString[0 .. 8];
    keyUserFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Layers need their scopes.
unittest {
  auto c = newContainer();
  registerApp(c);
  assert(failsWith(FlxErrorKind.forbidden, () { addChange(c, as("eve", "Personalize"), "CUSTOMER"); }));
  assert(failsWith(FlxErrorKind.forbidden, () { addChange(c, as("kim", "Adapt"), "VENDOR"); }));
  assert(failsWith(FlxErrorKind.forbidden, () { addChange(c, as("vic", "Read"), "USER"); }));
  auto delivered = addChange(c, as("max", "Manage"), "PARTNER");
  assert(delivered.versionId.isNull && c.ports.flexData.load(t, FlexApplicationId("sales"), as("eve", "Read")).changes.length == 1);
  assert(failsWith(FlxErrorKind.invalid, () { addChange(c, as("max", "Manage"), "CUSTOMER", "bad selector"); }));
  assert(c.ports.versions.draftOf(t, FlexApplicationId("sales"), Caller.system, false).isNull,
    "an invalid change opens no draft");
  // inactive applications accept nothing and serve nothing
  ApplicationInput off;
  off.status = "inactive";
  c.ports.applications.update(updateCommand(t, Caller.system, "sales", off, "status"));
  assert(failsWith(FlxErrorKind.ruleViolation, () { addChange(c, as("eve", "Personalize"), "USER"); }));
  assert(!c.ports.flexData.load(t, FlexApplicationId("sales"), as("eve", "Read")).available);
}

/// End users see and change only their own personalization.
unittest {
  auto c = newContainer();
  registerApp(c);
  auto ada = as("ada", "Personalize");
  auto bob = as("bob", "Personalize");
  auto admin = as("root", "Admin", "Personalize");
  auto mine = addChange(c, ada, "USER");
  assert(mine.userId == "ada");
  assert(c.ports.changes.list(t, bob).length == 0 && c.ports.changes.list(t, admin).length == 1);
  assert(failsWith(FlxErrorKind.notFound, () { c.ports.changes.get(t, mine.id, bob); }));
  assert(failsWith(FlxErrorKind.notFound, () { c.ports.changes.remove(t, mine.id, bob); }));

  ChangeInput forBob;
  forBob.applicationId = "sales";
  forBob.layer = "USER";
  forBob.changeType = "hideControl";
  forBob.selector = "x";
  forBob.userId = "bob";
  assert(failsWith(FlxErrorKind.forbidden, () { c.ports.changes.create(createCommand(t, ada, "", forBob)); }));
  assert(c.ports.changes.create(createCommand(t, admin, "", forBob)).userId == "bob", "support for bob");

  VariantInput v;
  v.applicationId = "sales";
  v.persistencyKey = "page--filterBar";
  v.name = "Mine";
  v.visibility = "public";
  v.isDefault = true;
  auto shared_ = c.ports.variants.create(createCommand(t, ada, "", v));
  assert(c.ports.variants.get(t, shared_.id, bob).name == "Mine", "public variants are visible");
  VariantInput rename;
  rename.name = "Taken";
  assert(failsWith(FlxErrorKind.forbidden, () {
      c.ports.variants.update(updateCommand(t, bob, shared_.id.value, rename, "name"));
    }));
  assert(failsWith(FlxErrorKind.conflict, () { c.ports.variants.create(createCommand(t, ada, "", v)); }), "name");
  v.name = "Second default";
  c.ports.variants.create(createCommand(t, ada, "", v));
  assert(!c.ports.variants.get(t, shared_.id, ada).isDefault, "one default per control and owner");

  PersonalizationInput p;
  p.applicationId = "sales";
  p.controlId = "page--table";
  p.content = `{"visible":["a"]}`;
  c.ports.personalizations.create(createCommand(t, ada, "", p));
  assert(failsWith(FlxErrorKind.conflict, () { c.ports.personalizations.create(createCommand(t, ada, "", p)); }));
  assert(c.ports.personalizations.list(t, bob).length == 0);
  auto data = c.ports.flexData.load(t, FlexApplicationId("sales"), as("ada", "Read"));
  assert(data.changes.length == 1 && data.variants.length == 2 && data.personalizations.length == 1);
  assert(c.ports.flexData.load(t, FlexApplicationId("sales"), as("bob", "Read")).variants.length == 2, "both of ada's variants are public");

  assert(failsWith(FlxErrorKind.forbidden, () { c.ports.personalizations.reset(t, FlexApplicationId("sales"), "ada", bob); }));
  auto reset = c.ports.personalizations.reset(t, FlexApplicationId("sales"), "", ada);
  assert(reset.personalizations == 1 && reset.changes == 1 && reset.variants == 2);
}

/// Deleting an application removes its content.
unittest {
  auto c = newContainer();
  registerApp(c);
  addChange(c, as("kim", "Adapt"), "CUSTOMER");
  addChange(c, as("ada", "Personalize"), "USER");
  assert(failsWith(FlxErrorKind.forbidden, () { c.ports.applications.remove(t, FlexApplicationId("sales"), as("kim", "Publish")); }));
  c.ports.applications.remove(t, FlexApplicationId("sales"), as("max", "Manage"));
  assert(c.ports.changes.list(t, Caller.system).length == 0 && c.ports.versions.list(t, Caller.system).length == 0);
  assert(c.audit.types.canFind("application.deleted"));
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer(StorageSetup.init, ["maxFailedLogins": Json(2)]);
  assert(c.ports.users.ensureAdministrator(t, "admin", strongPassword));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", strongPassword), "only for an empty tenant");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "kim";
  r.password = "key user password";
  r.roles = ["KeyUser"];
  r.language = "de";
  c.ports.users.createUser(r);

  LoginRequest login;
  login.tenantId = t;
  login.username = "kim";
  login.password = "key user password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Personalize", "Adapt"] && ok.user.language == "de");
  Json claims;
  assert(c.security.verifier.verify(ok.token.accessToken, claims) && claims["locale"].get!string == "de");
  auto ctx = c.security.resolve(() @trusted {
    import vibe.http.server : createTestHTTPServerRequest;
    import vibe.inet.url : URL;
    import vibe.http.common : HTTPMethod;
    import vibe.inet.message : InetHeaderMap;

    InetHeaderMap headers;
    headers["Authorization"] = "Bearer " ~ ok.token.accessToken;
    return createTestHTTPServerRequest(URL("http://localhost/x"), HTTPMethod.GET, headers);
  }(), "test");
  assert(ctx.authenticated && c.security.callerOf(ctx).has("Adapt") && !c.security.callerOf(ctx).has("Publish"));

  login.password = "wrong";
  assert(failsWith(FlxErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  assert(failsWith(FlxErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "key user password";
  assert(failsWith(FlxErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("kim"), UserId("admin"));
  c.ports.authentication.login(login);

  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("kim");
  profile.language = "fr";
  assert(failsWith(FlxErrorKind.invalid, () { c.ports.authentication.updateProfile(profile); }));
  profile.language = "en";
  assert(c.ports.authentication.updateProfile(profile).language == "en");

  assert(failsWith(FlxErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("kim")); }));
  assert(failsWith(FlxErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("kim"), UserId("kim")); }));
  assert(failsWith(FlxErrorKind.ruleViolation, () {
      c.ports.roles.remove(t, RoleId("KeyUser"), Caller.system);
    }), "built-in");
  RoleInput noAdmin;
  noAdmin.scopes = ["Read"];
  assert(failsWith(FlxErrorKind.ruleViolation, () {
      c.ports.roles.update(updateCommand(t, Caller.system, "Administrator", noAdmin, "scopes"));
    }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  registerApp(c);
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

  auto payload = Json([
    "applicationId": Json("sales"), "layer": Json("CUSTOMER"), "changeType": Json("rename"),
    "selector": Json("page--title"), "content": Json(`{"newText":"x"}`)
  ]);
  assert(status(() { c.engine.create(viewer, "Changes", payload); }) == 403, "set scope Personalize");
  RequestContext endUser = viewer;
  endUser.userId = "eve";
  endUser.scopes = ["Read", "Personalize"];
  assert(status(() { c.engine.create(endUser, "Changes", payload); }) == 403, "layer scope Adapt");

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(endUser, "Changes", payload);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Adapt'", e.msg);
  try {
    c.engine.read(viewer, "Applications", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Anwendung 'nope' wurde nicht gefunden", e.msg);

  RequestContext keyUser = viewer;
  keyUser.userId = "kim";
  keyUser.scopes = ["Read", "Personalize", "Adapt"];
  auto created = c.engine.create(keyUser, "Changes", payload);
  assert(created["versionStatus"].get!string == "draft" && created["editable"].get!bool);
  assert(created["content"].get!string == `{"newText":"x"}`);
  auto app = c.engine.read(viewer, "Applications", "sales");
  assert(app["hasDraft"].get!bool && app["changeCount"].get!long == 1);
  auto flex = c.engine.invoke(keyUser, "LoadFlexData", Json(["applicationId": Json("sales"), "draft": Json(true)]));
  assert(flex["draft"].get!bool && flex["changeCount"].get!long == 1);
  assert(status(() { c.engine.invoke(keyUser, "ActivateVersion", Json(["id": Json(app["draftVersionId"].get!string)])); }) == 403);
}

/// Demo content and statistics.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("ada"));
  assert(r.applications == 3 && r.versions == 3 && r.personalizations == 2, r.to!string);
  auto s = c.ports.statistics.compute(t);
  assert(s.applications == 3 && s.activeApplications == 2 && s.drafts == 1 && s.versions == 2, s.to!string);
  assert(s.deliveredChanges == 2 && s.userChanges == 1 && s.draftChanges == 3 && s.personalizedUsers == 1, s.to!string);
  assert(failsWith(FlxErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("ada")); }));
  auto data = c.ports.flexData.load(t, FlexApplicationId("sales.orders.manage"), as("ada", "Read"));
  assert(data.changes.length == 4 && data.changes[0].layer == FlexLayer.vendor && data.changes[$ - 1].layer == FlexLayer.user);
  assert(flexDataJson(data)["changes"].length == 4);
}
