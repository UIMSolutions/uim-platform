/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: keystores (real JKS,
/// JCEKS, PKCS#12 and PEM files; names per level and owner; sealed,
/// write-only files and passwords; quotas), key entries (certificate
/// details, validity, aliases), stored passwords; the lookup in the SAP
/// order subscription → application → account; tenants; the scopes (Read /
/// Lookup / Manage / Admin), the built-in login, the OData engine with
/// scope enforcement, German messages, notifications, the central search,
/// demo content and every storage backend (MongoDB only with
/// KEYSTORE_TEST_MONGO_URI).
module backend.tests.keystore_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, readText, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.keystore;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string sealKey = "a secret key for the tests of the keystore service";

/// A container over the storage with the built-in login (fast hashing).
private KstContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["secretKey"] = sealKey;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new KstContainer(loadKstConfig(o, "/nonexistent"), storage,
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

private KeystoreInput keystore(string name, string format, string content, string level = "account",
  string application = "", string subscription = "") {
  KeystoreInput i;
  i.name = name;
  i.format_ = format;
  i.content = content;
  i.level = level;
  i.applicationId = application;
  i.subscriptionId = subscription;
  return i;
}

/// Keystores on every level, entries and stored passwords: the shared setup of the flows.
private void setUpKeystores(KstContainer c, Caller caller) {
  with (c.ports) {
    auto trust = keystore("erp-truststore.jks", "jks", demoTrustJks);
    trust.password = "changeit";
    keystores.create(createCommand(t, caller, "erp-trust", trust));
    auto account = keystore("client.p12", "p12", demoClientP12);
    account.password = "account secret";
    keystores.create(createCommand(t, caller, "client-account", account));
    auto app = keystore("client.p12", "p12", demoClientP12, "application", "shop");
    app.password = "app secret";
    keystores.create(createCommand(t, caller, "client-shop", app));
    auto sub = keystore("client.p12", "p12", demoClientP12, "subscription", "shop", "acme");
    sub.password = "subscription secret";
    keystores.create(createCommand(t, caller, "client-acme", sub));
    keystores.create(createCommand(t, caller, "signing", keystore("signing.pem", "pem",
        demoSigningKey ~ demoRootCertificate)));

    KeyEntryInput server;
    server.keystoreId = "erp-trust";
    server.alias_ = "erp-server";
    server.content = demoServerCertificate;
    entries.create(createCommand(t, caller, "erp-server", server));
    KeyEntryInput old;
    old.keystoreId = "erp-trust";
    old.alias_ = "legacy";
    old.content = demoExpiredCertificate;
    entries.create(createCommand(t, caller, "legacy", old));

    KeyPasswordInput pw;
    pw.alias_ = "erp";
    pw.keystoreId = "erp-trust";
    pw.value = "changeit";
    passwords.create(createCommand(t, caller, "pw-erp", pw));
    pw.alias_ = "smtp";
    pw.applicationId = "shop";
    pw.keystoreId = "";
    pw.value = "smtp secret";
    passwords.create(createCommand(t, caller, "pw-smtp", pw));
  }
}

/// Maintenance and lookup, on any storage.
private void maintenanceFlow(KstContainer c) {
  setUpKeystores(c, system);
  with (c.ports) {
    // files and passwords are sealed at rest
    auto stored = c.store.get(cast(string) Collections.keystores, "t", "client-shop");
    assert(stored["password"].get!string.startsWith("enc:v1:") && !stored.toString.canFind("app secret"));
    assert(stored["content"].get!string.startsWith("enc:v1:") && !stored.toString.canFind(demoClientP12[0 .. 40]));
    auto trust = keystores.get(t, KeystoreId("erp-trust"), system);
    assert(trust.fileEntries == 1 && trust.sizeBytes > 0 && trust.fingerprint.length == 95, trust.fingerprint);
    assert(trust.accountId == "t", "the account defaults to the tenant");
    auto server = entries.get(t, KeyEntryId("erp-server"), system);
    assert(server.subject.canFind("erp") && server.validTo > 0 && server.content.startsWith("enc:v1:"), server.subject);
    // the blocks of an uploaded PEM keystore became its entries
    auto signing = entries.list(t, system).filter!(e => e.keystoreId.value == "signing").array;
    assert(signing.length == 2 && signing.any!(e => e.entryType == KeyEntryType.privateKey)
        && signing.any!(e => e.entryType == KeyEntryType.certificate), signing.map!(e => e.alias_).array.to!string);

    // the lookup order: subscription → application → account
    auto sub = lookup.resolve(LookupRequest(t, as("app", "Lookup"), "client.p12", "", "shop", "acme"));
    assert(sub.keystoreId == "client-acme" && sub.owner == "t/shop/acme" && sub.password == "subscription secret");
    assert(sub.content == demoClientP12 && sub.steps.length == 1 && sub.steps[0].found);
    auto app = lookup.resolve(LookupRequest(t, system, "CLIENT.P12", "", "shop", "other"));
    assert(app.keystoreId == "client-shop" && app.steps.length == 2 && !app.steps[0].found, "names are case insensitive");
    auto account = lookup.resolve(LookupRequest(t, system, "client.p12", "", "crm"));
    assert(account.keystoreId == "client-account" && account.level == "account" && account.password == "account secret");
    auto withEntries = lookup.resolve(LookupRequest(t, system, "erp-truststore.jks"));
    assert(withEntries.entries.length == 2 && withEntries.entries[0].alias_ == "erp-server");
    assert(withEntries.entries[0].content.canFind("BEGIN CERTIFICATE"), "entries are opened");
    assert(failsWith(KstErrorKind.notFound, () { lookup.resolve(LookupRequest(t, system, "nope.jks")); }));
    assert(failsWith(KstErrorKind.notFound, () { lookup.resolve(LookupRequest(t, system, "client.p12", "other")); }),
      "another account");
    auto file = lookup.download(t, KeystoreId("erp-trust"), system);
    assert(decodeBase64(file.content)[0 .. 4] == [0xFE, 0xED, 0xFE, 0xED], "a real JKS file");
    assert(keystores.get(t, KeystoreId("erp-trust"), system).lookups == 2);
    // stored passwords: application first, then the account
    assert(lookup.readPassword(PasswordRequest(t, system, "erp")).password == "changeit");
    assert(lookup.readPassword(PasswordRequest(t, system, "SMTP", "", "shop")).password == "smtp secret");
    assert(failsWith(KstErrorKind.notFound, () { lookup.readPassword(PasswordRequest(t, system, "smtp")); }));
    assert(lookup.readPasswordById(t, KeyPasswordId("pw-erp"), system).keystoreId == "erp-trust");
    assert(passwords.get(t, KeyPasswordId("pw-erp"), system).reads == 2);
  }
}

unittest {
  auto c = newContainer();
  maintenanceFlow(c);
  assert(c.audit.types.canFind("passwordRead.done") && c.audit.types.canFind("download.done"));
  assert(c.audit.types.canFind("lookup.failed") && c.audit.types.canFind("passwordRead.failed"));
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-kst-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  maintenanceFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  maintenanceFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) with the same key opens the secrets
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.keystores.list(t, system).length == 5);
  assert(other.ports.lookup.resolve(LookupRequest(t, system, "client.p12", "", "shop")).password == "app secret");

  // without a configured key, persistent storages keep the key in a file next to the data
  auto keyFile = buildPath(dir, "keys", "keystore.key");
  auto first = resolveMasterKey("", keyFile, true);
  assert(first.generated && exists(keyFile) && first.key.length >= 32);
  assert(resolveMasterKey("", keyFile, true).key == first.key && !resolveMasterKey("", keyFile, true).generated);
  assert(new HmacSecretCipher(first.key).open(new HmacSecretCipher(first.key).seal("x")) == "x");

  auto mongoUri = () @trusted { return environment.get("KEYSTORE_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_keystore_test_" ~ randomUUID.toString[0 .. 8];
    maintenanceFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Maintenance rules: files per format, names per level, write-only secrets, aliases, cascades, scopes.
unittest {
  auto c = newContainer();
  setUpKeystores(c, system);
  with (c.ports) {
    assert(failsWith(KstErrorKind.conflict, () {
        keystores.create(createCommand(t, system, "", keystore("CLIENT.p12", "p12", demoClientP12)));
      }), "names are unique per level and owner (case insensitive)");
    keystores.create(createCommand(t, system, "client-crm", keystore("client.p12", "p12", demoClientP12, "application",
        "crm"))); // another application: fine
    // the file must match its format
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.create(createCommand(t, system, "", keystore("x.jks", "jks", demoClientP12)));
      }), "a PKCS#12 file is no JKS");
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.create(createCommand(t, system, "", keystore("x.jceks", "jceks", demoTrustJks)));
      }), "a JKS file is no JCEKS");
    keystores.create(createCommand(t, system, "tokens", keystore("tokens.jceks", "jceks", demoTokenJceks)));
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.create(createCommand(t, system, "", keystore("x.pem", "pem", "no pem")));
      }));
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.create(createCommand(t, system, "", keystore("x.p12", "p12", "")));
      }), "a file is required");
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.create(createCommand(t, system, "", keystore("x.p12", "p12", demoClientP12, "subscription", "shop")));
      }), "a subscription keystore needs its subscription");

    // write-only: "" keeps the file and the password, a value replaces
    KeystoreInput change;
    change.description = "changed";
    keystores.update(updateCommand(t, system, "client-shop", change, "description", "password", "content"));
    assert(lookup.resolve(LookupRequest(t, system, "client.p12", "", "shop")).password == "app secret");
    change.password = "rotated";
    keystores.update(updateCommand(t, system, "client-shop", change, "password"));
    assert(lookup.resolve(LookupRequest(t, system, "client.p12", "", "shop")).password == "rotated");
    change.format_ = "jks";
    assert(failsWith(KstErrorKind.invalid, () {
        keystores.update(updateCommand(t, system, "client-shop", change, "format_"));
      }), "the stored file must still match a changed format");

    // entries: unique aliases per keystore, fixed keystore, contents checked
    KeyEntryInput dup;
    dup.keystoreId = "erp-trust";
    dup.alias_ = "ERP-SERVER";
    dup.content = demoRootCertificate;
    assert(failsWith(KstErrorKind.conflict, () { entries.create(createCommand(t, system, "", dup)); }));
    dup.keystoreId = "client-shop";
    entries.create(createCommand(t, system, "root-in-shop", dup)); // another keystore: fine
    KeyEntryInput move;
    move.keystoreId = "erp-trust";
    assert(failsWith(KstErrorKind.invalid, () {
        entries.update(updateCommand(t, system, "root-in-shop", move, "keystoreId"));
      }), "the keystore of an entry is fixed");
    KeyEntryInput garbage;
    garbage.keystoreId = "erp-trust";
    garbage.alias_ = "garbage";
    garbage.content = "not a certificate";
    assert(failsWith(KstErrorKind.invalid, () { entries.create(createCommand(t, system, "", garbage)); }));
    garbage.keystoreId = "missing";
    garbage.content = demoRootCertificate;
    assert(failsWith(KstErrorKind.notFound, () { entries.create(createCommand(t, system, "", garbage)); }));
    KeyEntryInput key;
    key.keystoreId = "client-shop";
    key.alias_ = "client-key";
    key.entryType = "privateKey";
    key.content = demoClientKey;
    assert(entries.create(createCommand(t, system, "", key)).keyAlgorithm.length > 0);
    key.alias_ = "aes";
    key.entryType = "secretKey";
    key.format_ = "der";
    key.content = demoTokenKey;
    assert(entries.create(createCommand(t, system, "", key)).keyAlgorithm == "AES-256");

    // passwords: unique per account and application
    KeyPasswordInput pw;
    pw.alias_ = "ERP";
    pw.value = "x";
    assert(failsWith(KstErrorKind.conflict, () { passwords.create(createCommand(t, system, "", pw)); }));
    pw.applicationId = "shop";
    passwords.create(createCommand(t, system, "pw-erp-shop", pw));

    // deleting a keystore deletes its entries and unlinks its passwords
    keystores.remove(t, KeystoreId("erp-trust"), system);
    assert(!entries.list(t, system).any!(e => e.keystoreId.value == "erp-trust"));
    assert(passwords.get(t, KeyPasswordId("pw-erp"), system).keystoreId.value.length == 0);

    // disabled keystores are skipped by the lookup and refused for downloads
    KeystoreInput off;
    off.status = "disabled";
    keystores.update(updateCommand(t, system, "client-acme", off, "status"));
    auto r = lookup.resolve(LookupRequest(t, system, "client.p12", "", "shop", "acme"));
    assert(r.keystoreId == "client-shop" && r.steps[0].disabled, "falls back to the application");
    assert(failsWith(KstErrorKind.ruleViolation, () { lookup.download(t, KeystoreId("client-acme"), system); }));

    // scopes: Read reads, Lookup opens, Manage maintains
    assert(keystores.list(t, as("vic", "Read")).length == 6);
    assert(failsWith(KstErrorKind.forbidden, () {
        lookup.resolve(LookupRequest(t, as("vic", "Read"), "client.p12"));
      }));
    assert(failsWith(KstErrorKind.forbidden, () {
        lookup.readPassword(PasswordRequest(t, as("vic", "Read"), "smtp", "", "shop"));
      }));
    assert(failsWith(KstErrorKind.forbidden, () {
        keystores.create(createCommand(t, as("app", "Lookup"), "", keystore("n.pem", "pem", demoRootCertificate)));
      }));
    keystores.create(createCommand(t, as("mia", "Manage"), "", keystore("n.pem", "pem", demoRootCertificate)));
  }
  assert(c.audit.types.canFind("lookup.done") && c.audit.types.canFind("keystore.updated"), c.audit.types.to!string);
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
    i.maxKeystores = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(KstErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).keystores == 2 && tenants.quotaOf(acme).passwords == 20);
    keystores.create(createCommand(acme, system, "a", keystore("a.pem", "pem", demoRootCertificate)));
    keystores.create(createCommand(acme, system, "b", keystore("b.pem", "pem", demoServerCertificate)));
    assert(failsWith(KstErrorKind.ruleViolation, () {
        keystores.create(createCommand(acme, system, "c", keystore("c.pem", "pem", demoRootCertificate)));
      }), "quota");
    assert(keystores.get(acme, KeystoreId("a"), system).accountId == "acme");
    assert(failsWith(KstErrorKind.notFound, () { keystores.get(t, KeystoreId("a"), system); }), "tenants are isolated");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).keystoreQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(KstErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(KstErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(keystores.list(acme, system).length == 0 && entries.list(acme, system).length == 0
        && users.listUsers(acme).length == 0, "offboarded");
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
  r.id = "app";
  r.password = "consumer password";
  r.roles = ["Consumer"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(KstErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "app";
  login.password = "consumer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Lookup"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "app" && ctx.hasScope("Lookup"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("app");
  profile.language = "de";
  profile.displayName = "Integration App";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Integration App");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("app");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new consumer password";
  assert(failsWith(KstErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "consumer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new consumer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(KstErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new consumer password";
  assert(failsWith(KstErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "app"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("app"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(KstErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("app");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(KstErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(KstErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Consumer"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpKeystores(c, Caller.system);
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

  auto body_ = Json(["id": Json("root"), "name": Json("root.pem"), "format": Json("pem"),
      "content": Json(demoRootCertificate), "password": Json("pem password")]);
  assert(status(() { c.engine.create(viewer, "Keystores", body_); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Lookup", "Manage"];
  auto row = c.engine.create(manager, "Keystores", body_);
  assert(row["hasPassword"].get!bool && row["password"].type == Json.Type.null_ && row["content"].type == Json.Type.null_);
  assert(!row.toString.canFind("pem password") && row["owner"].get!string == "t" && row["entryCount"].get!long == 1,
    row.toString);
  auto listed = c.engine.query(viewer, "Keystores", ["$filter": "format eq 'p12'"]);
  assert(listed.total == 3, listed.total.to!string);
  auto trust = c.engine.read(viewer, "Keystores", "erp-trust");
  assert(trust["validity"].get!string == "expired" && trust["entryCount"].get!long == 2, trust.toString);
  auto entryRows = c.engine.query(viewer, "KeyEntries", ["$filter": "keystoreId eq 'erp-trust'", "$orderby": "alias"]);
  assert(entryRows.total == 2 && entryRows.rows.all!(r => r["content"].type == Json.Type.null_));
  assert(entryRows.rows[0]["keystoreName"].get!string == "erp-truststore.jks");
  auto pwRows = c.engine.query(viewer, "Passwords", null);
  assert(pwRows.total == 2 && pwRows.rows.all!(r => r["value"].type == Json.Type.null_));

  assert(status(() { c.engine.invoke(viewer, "ResolveKeystore", Json(["name": Json("client.p12")])); }) == 403);
  auto found = c.engine.invoke(manager, "ResolveKeystore", Json(["name": Json("client.p12"),
      "applicationId": Json("shop"), "subscriptionId": Json("acme")]));
  assert(found["id"].get!string == "client-acme" && found["password"].get!string == "subscription secret");
  assert(found["trace"].get!string.canFind("subscription") && found["resolution"].get!string.canFind("t/shop/acme"));
  auto downloaded = c.engine.invoke(manager, "DownloadKeystore", Json(["id": Json("signing")]));
  assert(downloaded["content"].get!string.canFind("BEGIN PRIVATE KEY"));
  auto pw = c.engine.invoke(manager, "ReadPassword", Json(["alias": Json("smtp"), "applicationId": Json("shop")]));
  assert(pw["password"].get!string == "smtp secret");
  assert(c.engine.invoke(manager, "RevealPassword", Json(["id": Json("pw-erp")]))["password"].get!string == "changeit");
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["keystores"].get!long == 6 && stats["entries"].get!long == 5 && stats["lookups"].get!long == 2,
    stats.toString);
  assert(stats["passwordReads"].get!long == 2 && stats["subscriptionKeystores"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(manager, "Keystores", Json(["name": Json("x.jks"), "format": Json("jks"),
        "content": Json(demoClientP12)]));
    assert(false);
  } catch (EntitySetException e) {
    assert(localizedMessage(e).canFind("Keystore") || e.msg.canFind("Keystore"), e.msg);
  } catch (KeystoreException e) {
    assert(e.localized("de").canFind("kein jks-Keystore"), e.localized("de"));
  }
}

/// Notifications: expiring and expired entries, disabled keystores, changes of others; the search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  setUpKeystores(c, as("dana", "Manage"));
  with (c.ports) {
    assert(!notifications.list(t, as("dana", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    KeyEntryInput soon;
    soon.keystoreId = "client-shop";
    soon.alias_ = "rotating";
    soon.entryType = "secretKey";
    soon.format_ = "der";
    soon.content = demoTokenKey;
    soon.validTo = "2026-06-10";
    entries.create(createCommand(t, system, "soon", soon));
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    auto expiring = notes.filter!(n => n.kind == "entryExpiring").array;
    assert(expiring.length == 1 && expiring[0].title.canFind("läuft in 9 Tagen ab"), expiring.map!(n => n.title)
        .array.to!string);
    assert(notes.any!(n => n.kind == "entryExpired" && n.targetId == "legacy" && n.parentId == "erp-trust"));
    assert(notes.any!(n => n.kind == "change" && n.targetType == "keystore"), "changes of others");
    KeystoreInput off;
    off.status = "disabled";
    keystores.update(updateCommand(t, system, "client-acme", off, "status"));
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "keystoreDisabled"));
    auto h = housekeeping.run(t, UserId("system"));
    assert(h.expiringEntries == 1 && h.expiredEntries == 1, resultJson(h).toString);

    auto hits = search.search(t, "client", 10, as("vic", "Read"));
    assert(hits.length >= 3 && hits[0].type == "keystore", hits.map!(x => x.title).array.to!string);
    assert(search.search(t, "erp-server", 10, as("vic", "Read")).any!(x => x.type == "entry" && x.parentId == "erp-trust"));
    assert(search.search(t, "smtp", 10, as("vic", "Read")).any!(x => x.type == "password"));
    assert(search.search(t, "smtp secret", 10, as("vic", "Read")).length == 0, "secrets are never searched");
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping of the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.keystores == 6 && r.entries == 9 && r.passwords == 4, resultJson(r).toString);
  assert(failsWith(KstErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.keystores == 6 && s.disabledKeystores == 1 && s.applicationKeystores == 2 && s.subscriptionKeystores == 1,
    s.to!string);
  assert(s.expiredEntries == 1 && s.expiringEntries == 1 && s.secretKeyEntries == 1 && s.privateKeyEntries == 2, s.to!string);
  // the lookup order of the demo: ACME Retail gets its own client certificate
  auto acme = c.ports.lookup.resolve(LookupRequest(t, system, "shop-client.p12", "", "web-shop", "acme-retail"));
  assert(acme.keystoreId == "shop-client-acme" && acme.password == "changeit");
  assert(c.ports.lookup.resolve(LookupRequest(t, system, "shop-client.p12", "", "web-shop", "other")).keystoreId
      == "shop-client");
  assert(failsWith(KstErrorKind.notFound, () {
      c.ports.lookup.resolve(LookupRequest(t, system, "partner-2024.jks"));
    }), "disabled");
  assert(c.ports.lookup.readPassword(PasswordRequest(t, system, "smtp-relay", "", "web-shop")).password
      == "Smtp-Secret-2026");
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.logEntries > 0, resultJson(h).toString);
}
