/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: certificates, fragments
/// and destinations (names per level, references, sealed write-only
/// secrets, quotas); the lookup (instance preference, fragments, opened
/// credentials, auth tokens of the token service, certificates); the
/// connection check; import and export; tenants; the scopes (Read / Lookup
/// / Manage / Admin), the built-in login, the OData engine with scope
/// enforcement, German messages, notifications, the central search, demo
/// content and every storage backend (MongoDB only with
/// DESTINATION_TEST_MONGO_URI).
module backend.tests.destination_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, readText, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.destination;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string sealKey = "a secret key for the tests of the destination service";

/// A remote landscape: an OAuth token service, an API answering 200, one
/// answering 401, one answering 503 and an unreachable host.
private ScriptedHttpGateway newLandscape() {
  return new ScriptedHttpGateway((HttpExchange x) {
    if (x.url.canFind("unreachable"))
      return HttpOutcome(false, 0, "", "connection refused", 3);
    if (x.url.canFind("/oauth/token")) {
      if (!x.headers.get("Authorization", "").startsWith("Basic "))
        return HttpOutcome(true, 401, `{"error":"invalid_client"}`, "", 2);
      return HttpOutcome(true, 200, `{"access_token":"tok-123","token_type":"bearer","expires_in":3600}`, "", 2);
    }
    if (x.url.canFind("locked"))
      return HttpOutcome(true, 401, "", "", 4);
    if (x.url.canFind("broken"))
      return HttpOutcome(true, 503, "", "", 4);
    return HttpOutcome(true, 200, "{}", "", 12);
  });
}

/// A container over the storage with the built-in login (fast hashing).
private DstContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null,
  IHttpGateway http = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["secretKey"] = sealKey;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new DstContainer(loadDstConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(nowStdTime()), http !is null ? http : newLandscape());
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

private DestinationInput http(string name, string url, string authentication = "NoAuthentication") {
  DestinationInput i;
  i.name = name;
  i.url = url;
  i.authentication = authentication;
  return i;
}

/// Certificates, fragments and destinations: the shared setup of the flows.
private void setUpDestinations(DstContainer c, Caller caller) {
  with (c.ports) {
    CertificateInput trust;
    trust.name = "erp.pem";
    trust.kind = "truststore";
    trust.content = demoServerCertificate;
    certificates.create(createCommand(t, caller, "erp-trust", trust));
    CertificateInput key;
    key.name = "client.p12";
    key.kind = "keystore";
    key.format_ = "p12";
    key.content = "TUlJS1pnSUJBekNDQ2l3R0NTcUdTSWIzRFFFSEFhQ0NDaDBFZ2dvWk1JSUtGVENDQks4R0NTcUc=";
    key.password = "changeit";
    key.validTo = "2099-12-31";
    certificates.create(createCommand(t, caller, "client-key", key));

    FragmentInput prod;
    prod.name = "prod";
    prod.url = "https://erp.prod.example.com/api";
    prod.user = "PROD_USER";
    prod.password = "prod password";
    prod.properties = ["sap-client=300"];
    fragments.create(createCommand(t, caller, "prod", prod));

    auto erp = http("ERP", "https://erp.dev.example.com/api", "BasicAuthentication");
    erp.user = "DEV_USER";
    erp.password = "dev password";
    erp.trustStoreId = "erp-trust";
    erp.properties = ["sap-client=100", "URL.headers.X-Trace=on"];
    destinations.create(createCommand(t, caller, "erp", erp));

    auto instance = http("ERP", "https://erp.qa.example.com/api", "BasicAuthentication");
    instance.user = "QA_USER";
    instance.password = "qa password";
    instance.level = "serviceInstance";
    instance.serviceInstance = "wf-1";
    destinations.create(createCommand(t, caller, "erp-wf", instance));

    auto sf = http("SF", "https://api.example.com/odata", "OAuth2ClientCredentials");
    sf.clientId = "cid";
    sf.clientSecret = "client secret";
    sf.tokenServiceUrl = "https://auth.example.com/oauth/token";
    destinations.create(createCommand(t, caller, "sf", sf));

    auto mtls = http("Partner", "https://partner.example.com", "ClientCertificateAuthentication");
    mtls.keyStoreId = "client-key";
    destinations.create(createCommand(t, caller, "partner", mtls));
  }
}

/// Maintenance and lookup, on any storage.
private void maintenanceFlow(DstContainer c) {
  setUpDestinations(c, system);
  with (c.ports) {
    // secrets are sealed at rest and never part of the entity's readable fields
    auto stored = c.store.get(cast(string) Collections.destinations, "t", "erp");
    assert(stored["password"].get!string.startsWith("enc:v1:") && !stored.toString.canFind("dev password"));
    auto cert = certificates.get(t, CertificateId("erp-trust"), system);
    assert(cert.subject == "CN=erp.example.com, O=UIM Demo, C=DE" && cert.serialNumber == "1234", cert.subject);
    assert(cert.content.startsWith("enc:v1:") && cert.fingerprint.startsWith("6D:92:3E"));
    auto key = certificates.get(t, CertificateId("client-key"), system);
    assert(key.validTo > 0 && key.fingerprint.length == 95 && key.password.startsWith("enc:v1:"));

    // the subaccount destination, with its truststore
    auto r = lookup.find(LookupRequest(t, system, "ERP"));
    assert(r.owner == "subaccount" && r.destinationId == "erp");
    auto conf = r.toJson()["destinationConfiguration"];
    assert(conf["URL"].get!string == "https://erp.dev.example.com/api" && conf["Password"].get!string == "dev password");
    assert(conf["sap-client"].get!string == "100" && conf["TrustStoreLocation"].get!string == "erp.pem");
    assert(r.authTokens.length == 1 && r.authTokens[0].httpHeaderValue == basicAuthorization("DEV_USER", "dev password"));
    assert(r.certificates.length == 1 && r.certificates[0].content.canFind("BEGIN CERTIFICATE"));
    // the instance's destination wins; a requested fragment overrides
    assert(lookup.find(LookupRequest(t, system, "ERP", "wf-1")).toJson()["destinationConfiguration"]["User"].get!string
        == "QA_USER");
    auto p = lookup.find(LookupRequest(t, system, "ERP", "", "prod")).toJson();
    assert(p["destinationConfiguration"]["URL"].get!string == "https://erp.prod.example.com/api");
    assert(p["destinationConfiguration"]["sap-client"].get!string == "300" && p["fragments"][0].get!string == "prod");
    assert(p["authTokens"][0]["value"].get!string == basicAuthorization("PROD_USER", "prod password")["Basic ".length .. $]);
    assert(failsWith(DstErrorKind.notFound, () { lookup.find(LookupRequest(t, system, "erp")); }), "case sensitive");
    assert(failsWith(DstErrorKind.notFound, () { lookup.find(LookupRequest(t, system, "ERP", "", "nope")); }));
    // OAuth2 client credentials: the token of the token service
    auto sf = lookup.find(LookupRequest(t, system, "SF"));
    assert(sf.authTokens[0].value == "tok-123" && sf.authTokens[0].type == "Bearer" && sf.authTokens[0].expiresIn == 3600);
    assert(sf.toJson()["destinationConfiguration"]["clientSecret"].get!string == "client secret");
    // client certificate: the keystore with its password
    auto partner = lookup.find(LookupRequest(t, system, "Partner"));
    assert(partner.authTokens.length == 0 && partner.certificates[0].kind == "keystore");
    assert(partner.certificates[0].password == "changeit");
    assert(destinations.get(t, DestinationId("erp"), system).lookups == 2, "the instance destination counts its own");
    assert(destinations.get(t, DestinationId("erp-wf"), system).lookups == 1);
  }
}

unittest {
  maintenanceFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-dst-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  maintenanceFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  maintenanceFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) with the same key opens the secrets
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.destinations.list(t, system).length == 4);
  assert(other.ports.lookup.find(LookupRequest(t, system, "SF")).toJson()["destinationConfiguration"]["clientSecret"]
      .get!string == "client secret");

  // without a configured key, persistent storages keep the key in a file next to the data
  auto keyFile = buildPath(dir, "keys", "destination.key");
  auto first = resolveMasterKey("", keyFile, true);
  assert(first.generated && exists(keyFile) && first.key.length >= 32);
  assert(resolveMasterKey("", keyFile, true).key == first.key && !resolveMasterKey("", keyFile, true).generated);
  assert(new HmacSecretCipher(first.key).open(new HmacSecretCipher(first.key).seal("x")) == "x");

  auto mongoUri = () @trusted { return environment.get("DESTINATION_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_destination_test_" ~ randomUUID.toString[0 .. 8];
    maintenanceFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Maintenance rules: names per level, references, write-only secrets, usage, quotas.
unittest {
  auto c = newContainer();
  setUpDestinations(c, system);
  with (c.ports) {
    assert(failsWith(DstErrorKind.conflict, () {
        destinations.create(createCommand(t, system, "", http("erp", "https://x.example.com")));
      }), "names are unique per level (case insensitive)");
    auto other = http("ERP", "https://x.example.com");
    other.level = "serviceInstance";
    other.serviceInstance = "wf-2";
    destinations.create(createCommand(t, system, "erp-wf2", other)); // another instance: fine
    auto bad = http("Bad", "https://x.example.com");
    bad.fragments = ["missing"];
    assert(failsWith(DstErrorKind.notFound, () { destinations.create(createCommand(t, system, "", bad)); }));
    bad.fragments = null;
    bad.keyStoreId = "erp-trust";
    assert(failsWith(DstErrorKind.invalid, () { destinations.create(createCommand(t, system, "", bad)); }),
      "a truststore is no keystore");
    bad.keyStoreId = "";
    bad.properties = ["URL=https://y"];
    assert(failsWith(DstErrorKind.invalid, () { destinations.create(createCommand(t, system, "", bad)); }), "reserved");
    bad.properties = null;
    bad.authentication = "BasicAuthentication";
    assert(failsWith(DstErrorKind.invalid, () { destinations.create(createCommand(t, system, "", bad)); }),
      "basic needs user and password");

    // write-only secrets: "" keeps, a value replaces, a new authentication drops them
    DestinationInput change;
    change.description = "changed";
    change.password = "";
    destinations.update(updateCommand(t, system, "erp", change, "description", "password"));
    assert(lookup.find(LookupRequest(t, system, "ERP")).toJson()["destinationConfiguration"]["Password"].get!string
        == "dev password");
    change.password = "rotated password";
    destinations.update(updateCommand(t, system, "erp", change, "password"));
    assert(lookup.find(LookupRequest(t, system, "ERP")).toJson()["destinationConfiguration"]["Password"].get!string
        == "rotated password");
    change.authentication = "NoAuthentication";
    auto noAuth = destinations.update(updateCommand(t, system, "erp", change, "authentication"));
    assert(noAuth.password.length == 0 && noAuth.user == "DEV_USER", "the unused password is removed");

    // used fragments and certificates stay
    auto withFragment = http("WithFragment", "https://x.example.com");
    withFragment.fragments = ["prod"];
    destinations.create(createCommand(t, system, "with-fragment", withFragment));
    assert(failsWith(DstErrorKind.ruleViolation, () { fragments.remove(t, FragmentId("prod"), system); }));
    assert(failsWith(DstErrorKind.ruleViolation, () { certificates.remove(t, CertificateId("client-key"), system); }));
    destinations.remove(t, DestinationId("with-fragment"), system);
    fragments.remove(t, FragmentId("prod"), system);
    CertificateInput kind;
    kind.kind = "truststore";
    assert(failsWith(DstErrorKind.invalid, () {
        certificates.update(updateCommand(t, system, "client-key", kind, "kind"));
      }), "the kind is fixed");
    CertificateInput garbage;
    garbage.name = "bad.pem";
    garbage.content = "not a certificate";
    assert(failsWith(DstErrorKind.invalid, () { certificates.create(createCommand(t, system, "", garbage)); }));

    // scopes: Read reads, Lookup finds, Manage maintains
    assert(destinations.list(t, as("vic", "Read")).length == 5);
    assert(failsWith(DstErrorKind.forbidden, () { lookup.find(LookupRequest(t, as("vic", "Read"), "ERP")); }));
    lookup.find(LookupRequest(t, as("app", "Lookup"), "ERP"));
    assert(failsWith(DstErrorKind.forbidden, () {
        destinations.create(createCommand(t, as("app", "Lookup"), "", http("New", "https://n.example.com")));
      }));
    destinations.create(createCommand(t, as("mia", "Manage"), "", http("New", "https://n.example.com")));
    // inactive destinations are not found
    DestinationInput off;
    off.status = "inactive";
    destinations.update(updateCommand(t, system, "sf", off, "status"));
    assert(failsWith(DstErrorKind.notFound, () { lookup.find(LookupRequest(t, system, "SF")); }));
  }
  assert(c.audit.types.canFind("lookup.done") && c.audit.types.canFind("destination.updated"));
}

/// Connection checks: reachable, refused, server error, unreachable, on-premise, token failures.
unittest {
  auto gw = newLandscape();
  auto c = newContainer(StorageSetup.init, null, gw);
  setUpDestinations(c, system);
  with (c.ports) {
    auto ok = destinations.checkConnection(t, DestinationId("erp"), system);
    assert(ok.checkStatus == ConnectionStatus.ok && decodeMessage("en", ok.checkMessage).startsWith("Reachable: HTTP 200"));
    auto sent = gw.sent[$ - 1];
    assert(sent.headers["Authorization"] == basicAuthorization("DEV_USER", "dev password") && sent.headers["X-Trace"] == "on");
    assert(sent.url == "https://erp.dev.example.com/api");
    auto sf = destinations.checkConnection(t, DestinationId("sf"), system);
    assert(sf.checkStatus == ConnectionStatus.ok && gw.sent[$ - 1].headers["Authorization"] == "Bearer tok-123");

    void set(string id, string url) {
      DestinationInput i;
      i.url = url;
      destinations.update(updateCommand(t, system, id, i, "url"));
    }

    set("partner", "https://locked.example.com");
    assert(destinations.checkConnection(t, DestinationId("partner"), system).checkStatus == ConnectionStatus.warning);
    set("partner", "https://broken.example.com");
    assert(destinations.checkConnection(t, DestinationId("partner"), system).checkStatus == ConnectionStatus.failed);
    set("partner", "https://unreachable.example.com");
    auto down = destinations.checkConnection(t, DestinationId("partner"), system);
    assert(down.checkStatus == ConnectionStatus.failed && decodeMessage("de", down.checkMessage).startsWith("Nicht erreichbar"));
    // a change resets the result
    set("partner", "https://partner.example.com");
    assert(destinations.get(t, DestinationId("partner"), system).checkStatus == ConnectionStatus.unchecked);

    auto rfc = http("RFC", "", "BasicAuthentication");
    rfc.destinationType = "RFC";
    rfc.proxyType = "OnPremise";
    rfc.locationId = "WDF";
    rfc.user = "u";
    rfc.password = "p";
    destinations.create(createCommand(t, system, "rfc", rfc));
    auto sent0 = gw.sent.length;
    assert(destinations.checkConnection(t, DestinationId("rfc"), system).checkStatus == ConnectionStatus.warning);
    assert(gw.sent.length == sent0, "nothing is sent to on-premise systems");
    assert(failsWith(DstErrorKind.forbidden, () { destinations.checkConnection(t, DestinationId("erp"), as("vic", "Read", "Lookup")); }));
    // a failed check is a notification
    set("partner", "https://unreachable.example.com");
    destinations.checkConnection(t, DestinationId("partner"), system);
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "failedCheck" && n.targetId == "partner"));
  }
  // switched off outbound connections: configuration only, no tokens
  Json[string] o;
  o["storage"] = "memory";
  o["allowOutbound"] = false;
  o["passwordIterations"] = 1000;
  auto offline = new DstContainer(loadDstConfig(o, "/nonexistent"));
  offline.audit.log = false;
  setUpDestinations(offline, system);
  auto r = offline.ports.destinations.checkConnection(t, DestinationId("sf"), system);
  assert(r.checkStatus == ConnectionStatus.warning && decodeMessage("en", r.checkMessage).canFind("switched off"));
  assert(offline.ports.lookup.find(LookupRequest(t, system, "SF")).authTokens[0].error.canFind("switched off"));
}

/// Import and export in the SAP BTP format.
unittest {
  auto c = newContainer();
  setUpDestinations(c, system);
  with (c.ports) {
    auto exported = lookup.exportDestinations(t, as("app", "Lookup"));
    assert(exported.length == 4 && !exported.toString.canFind("dev password"), "no secrets");
    auto erp = exported.get!(Json[]).filter!(e => e["Name"].get!string == "ERP" && "InstanceId" !in e).front;
    assert(erp["sap-client"].get!string == "100" && erp["TrustStoreLocation"].get!string == "erp.pem");

    auto target = newContainer();
    CertificateInput trust;
    trust.name = "erp.pem";
    trust.kind = "truststore";
    trust.content = demoServerCertificate;
    target.ports.certificates.create(createCommand(t, system, "", trust));
    auto content = Json(exported.toString);
    auto r = target.ports.lookup.importDestinations(t, content, false, system);
    // basic and OAuth need their secrets and the keystore is missing: an export does not carry them
    assert(r.created == 0 && r.failed == 4 && r.errors.length == 4, resultJson(r).toString);
    assert(r.errors.canFind!(e => e.canFind("needs Password")) && r.errors.canFind!(e => e.canFind("client.p12")));
    auto plain = parseJsonString(`[{"Name":"Reporting","Type":"TCP","URL":"db.example.com:5432"}]`);
    assert(target.ports.lookup.importDestinations(t, plain, false, system).created == 1);
    auto again = target.ports.lookup.importDestinations(t, plain, false, system);
    assert(again.skipped == 1 && again.created == 0);
    auto withSecret = parseJsonString(`[{"Name":"ERP","Type":"HTTP","URL":"https://erp.new.example.com",
      "Authentication":"BasicAuthentication","User":"u","Password":"p","sap-client":"500"}]`);
    auto updated = target.ports.lookup.importDestinations(t, withSecret, true, system);
    assert(updated.created == 1, resultJson(updated).toString);
    assert(target.ports.lookup.importDestinations(t, withSecret, true, system).updated == 1, "overwrite updates");
    auto found = target.ports.lookup.find(LookupRequest(t, system, "ERP")).toJson()["destinationConfiguration"];
    assert(found["URL"].get!string == "https://erp.new.example.com" && found["sap-client"].get!string == "500");
    assert(failsWith(DstErrorKind.forbidden, () { target.ports.lookup.importDestinations(t, withSecret, true, as("app", "Lookup")); }));
    assert(failsWith(DstErrorKind.invalid, () { target.ports.lookup.importDestinations(t, Json("{no json"), true, system); }));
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
    i.maxDestinations = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(DstErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).destinations == 2 && tenants.quotaOf(acme).certificates == 5);
    destinations.create(createCommand(acme, system, "a", http("A", "https://a.example.com")));
    destinations.create(createCommand(acme, system, "b", http("B", "https://b.example.com")));
    assert(failsWith(DstErrorKind.ruleViolation, () {
        destinations.create(createCommand(acme, system, "c", http("C", "https://c.example.com")));
      }), "quota");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).destinationQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(DstErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(DstErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(destinations.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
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
  assert(failsWith(DstErrorKind.invalid, () { c.ports.users.createUser(r); }));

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
  assert(failsWith(DstErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "consumer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new consumer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(DstErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new consumer password";
  assert(failsWith(DstErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "app"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("app"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(DstErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("app");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(DstErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(DstErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Consumer"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpDestinations(c, Caller.system);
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

  auto body_ = parseJsonString(`{"id":"crm","name":"CRM","destinationType":"HTTP","url":"https://crm.example.com",
    "authentication":"BasicAuthentication","user":"crm","password":"crm password",
    "properties":["sap-client=100","ldap.basedn=dc=example,dc=com"]}`);
  assert(status(() { c.engine.create(viewer, "Destinations", body_); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Lookup", "Manage"];
  auto row = c.engine.create(manager, "Destinations", body_);
  assert(row["hasPassword"].get!bool && row["password"].type == Json.Type.null_ && !row.toString.canFind("crm password"));
  assert(row["properties"].length == 2 && row["checkStatus"].get!string == "unchecked", row.toString);
  auto listed = c.engine.query(viewer, "Destinations", ["$filter": "authentication eq 'BasicAuthentication'"]);
  assert(listed.total == 3, listed.total.to!string);
  auto certs = c.engine.query(viewer, "Certificates", null);
  assert(certs.rows.all!(r => r["content"].type == Json.Type.null_));
  assert(certs.rows.any!(r => r["name"].get!string == "erp.pem" && r["usage"].get!long == 1));

  assert(status(() { c.engine.invoke(viewer, "FindDestination", Json(["name": Json("CRM")])); }) == 403);
  auto found = c.engine.invoke(manager, "FindDestination", Json(["name": Json("CRM")]));
  assert(found["configuration"].get!string.canFind("crm password") && found["owner"].get!string == "subaccount");
  auto checked = c.engine.invoke(manager, "CheckConnection", Json(["id": Json("crm")]));
  assert(checked["checkStatus"].get!string == "ok", checked.toString);
  auto exported = c.engine.invoke(manager, "ExportDestinations", Json.emptyObject);
  assert(exported["count"].get!long == 5);
  auto imported = c.engine.invoke(manager, "ImportDestinations", Json(["content": Json(`[{"Name":"Plain","Type":"TCP","URL":"db:5432"}]`),
      "overwrite": Json(false)]));
  assert(imported["created"].get!long == 1, imported.toString);
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["destinations"].get!long == 6 && stats["certificates"].get!long == 2 && stats["lookups"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(manager, "Destinations", parseJsonString(`{"name":"X","url":"ftp://x"}`));
    assert(false);
  } catch (EntitySetException e) {
    assert(localizedMessage(e).canFind("ungültig") || e.msg.canFind("ungültig"), e.msg);
  } catch (DestinationException e) {
    assert(e.localized("de").canFind("ungültig"), e.localized("de"));
  }
}

/// Notifications: expiring and expired certificates, changes of others; the search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  setUpDestinations(c, as("dana", "Manage"));
  with (c.ports) {
    CertificateInput soon;
    soon.name = "soon.p12";
    soon.format_ = "p12";
    soon.content = "TUlJS1pnSUJBekNDQ2l3R0NTcUdTSWIzRFFFSEFhQ0NDaDBFZ2dvWk1JSUtGVENDQks4R0NTcUc=";
    soon.validTo = "2026-06-10";
    certificates.create(createCommand(t, system, "soon", soon));
    soon.name = "old.p12";
    soon.validTo = "2026-05-01";
    certificates.create(createCommand(t, system, "old", soon));
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    auto expiring = notes.filter!(n => n.kind == "certificateExpiring").array;
    assert(expiring.length == 1 && expiring[0].title.canFind("läuft in 9 Tagen ab"), expiring.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.kind == "certificateExpired" && n.targetId == "old"));
    assert(notes.any!(n => n.kind == "change" && n.targetType == "destination"), "changes of others");
    assert(!notifications.list(t, as("dana", "Read"), "en").any!(n => n.kind == "change" && n.title.canFind("Destination created")),
      "not the own changes");
    auto h = housekeeping.run(t, UserId("system"));
    assert(h.expiringCertificates == 1 && h.expiredCertificates == 1);

    auto hits = search.search(t, "erp", 10, as("vic", "Read"));
    assert(hits.length >= 3 && hits[0].type == "destination" && hits[0].title == "ERP", hits.map!(x => x.title).array.to!string);
    assert(search.search(t, "erp.example.com", 10, as("vic", "Read")).any!(x => x.type == "certificate"), "by subject");
    assert(search.search(t, "dev password", 10, as("vic", "Read")).length == 0, "secrets are never searched");
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping of the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.certificates == 4 && r.fragments == 2 && r.destinations == 10, resultJson(r).toString);
  assert(failsWith(DstErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.destinations == 10 && s.inactiveDestinations == 1 && s.onPremiseDestinations == 1 && s.instanceDestinations == 1);
  assert(s.expiringCertificates == 1 && s.expiredCertificates == 1 && s.keystores == 2 && s.truststores == 2);
  // the instance destination with its fragment
  auto wf = c.ports.lookup.find(LookupRequest(t, system, "S4HANA_Sales", "workflow-prod")).toJson();
  assert(wf["destinationConfiguration"]["URL.queries.sap-language"].get!string == "DE");
  assert(wf["owner"]["InstanceId"].get!string == "workflow-prod");
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["authentications"].length == 11 && caps["builtInRoles"].length == 4);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.logEntries > 0, resultJson(h).toString);
}
