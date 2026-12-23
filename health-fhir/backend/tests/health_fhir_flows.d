/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: FHIR resources (attributes and
/// documents in step, references, rules, versions, search), scopes, tenants
/// (onboarding, plan quotas, suspension, offboarding), the built-in login (users,
/// roles, profile, password, locks), the OData engine with scope enforcement,
/// notifications, the central search, demo data, housekeeping and every storage
/// backend (MongoDB only with HEALTHFHIR_TEST_MONGO_URI).
module backend.tests.health_fhir_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.health_fhir;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private HealthFhirContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new HealthFhirContainer(loadHealthFhirConfig(o, "/nonexistent"), storage,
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

private InputOf!Patient person(string family, string given = "Ada") {
  InputOf!Patient i;
  i.family = family;
  i.givenNames = given;
  return i;
}

private InputOf!Observation potassium(string patient, string value, string interpretation = "") {
  InputOf!Observation i;
  i.patientId = patient;
  i.status = "final";
  i.codeSystem = "http://loinc.org";
  i.code = "2823-3";
  i.name = "Potassium";
  i.value = value;
  i.unit = "mmol/L";
  i.interpretation = interpretation;
  return i;
}

private string[] idsOf(FhirSearchResult r) {
  return r.entries.map!(e => e.id).array;
}

/// Attributes and documents of the same resources, on any storage.
private void clinicalFlow(HealthFhirContainer c) {
  auto patients = c.ports.fhir["Patient"], observations = c.ports.fhir["Observation"];
  // a document with elements the service has no attribute for
  auto ada = patients.saveResource(t, "ada", parseJsonString(`{"resourceType":"Patient","id":"ada","name":[{"use":"official",
    "family":"Lovelace","given":["Ada","Augusta"]},{"use":"maiden","family":"Byron"}],"birthDate":"1815-12-10","gender":"female",
    "maritalStatus":{"text":"married"},"telecom":[{"system":"phone","value":"1","use":"home"}],"_birthDate":{"extension":[{"url":
    "urn:x","valueString":"morning"}]},"meta":{"versionId":"99","profile":["urn:profile"]}}`), "", system);
  assert(ada.created && ada.revision == 1 && ada.resource["meta"]["versionId"].get!string == "1"
      && ada.resource["meta"]["profile"].length == 1);
  auto p = c.ports.patients.get(t, PatientId("ada"), system);
  assert(p.family == "Lovelace" && p.givenNames == "Ada Augusta" && p.gender == Gender.female && p.phone == "1");

  // a change of attributes keeps the rest of the document
  InputOf!Patient change;
  change.family = "King";
  change.email = "ada@example.org";
  c.ports.patients.update(updateCommand(t, system, "ada", change, "family", "email"));
  auto r = patients.read(t, "ada", system);
  assert(r.revision == 2 && r.resource["name"][0]["family"].get!string == "King" && r.resource["name"][0]["use"].get!string == "official");
  assert(r.resource["name"].length == 2 && r.resource["maritalStatus"]["text"].get!string == "married"
      && r.resource["telecom"].length == 2 && "_birthDate" in r.resource, r.resource.toString);
  change.phone = "";
  c.ports.patients.update(updateCommand(t, system, "ada", change, "phone"));
  assert(patients.read(t, "ada", system).resource["telecom"].length == 1);

  // attributes → document
  auto o = c.ports.observations.create(createCommand(t, system, "k1", potassium("ada", "6.8", "HH")));
  auto document = observations.read(t, "k1", system).resource;
  assert(document["valueQuantity"]["value"].get!double == 6.8 && document["code"]["coding"][0]["code"].get!string == "2823-3"
      && document["subject"]["reference"].get!string == "Patient/ada", document.toString);
  assert(o.isCritical);

  // versions
  document["status"] = "amended";
  assert(failsWith(HealthFhirErrorKind.conflict, () { observations.saveResource(t, "k1", document, "7", system); }));
  assert(observations.saveResource(t, "k1", document, "1", system).revision == 2);

  // references
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { patients.removeResource(t, "ada", "", system); }));
  assert(failsWith(HealthFhirErrorKind.invalid, () {
      c.ports.observations.create(createCommand(t, system, "", potassium("nobody", "4")));
    }));
  assert(observations.ofPatient(t, "ada", system).length == 1 && patients.ofPatient(t, "ada", system).length == 0);
  observations.removeResource(t, "k1", "2", system);
  patients.removeResource(t, "ada", "", system);
  assert(c.ports.patients.list(t, system).length == 0);
  c.ports.patients.create(createCommand(t, system, "kept", person("Kept")));
}

/// Patients and observations by attributes and as FHIR documents.
unittest {
  clinicalFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-health-fhir-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  clinicalFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  clinicalFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.patients.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("HEALTHFHIR_TEST_MONGO_URI", ""); }();
  if (mongoUri.length)
    clinicalFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri,
        "uim_health_fhir_test_" ~ randomUUID.toString[0 .. 8]))));
}

/// Rules: required attributes, one patient per encounter, fixed patients, organizations, refused documents.
unittest {
  auto c = newContainer();
  bool refused(string type, string document, HealthFhirErrorKind kind = HealthFhirErrorKind.invalid) {
    return failsWith(kind, () { c.ports.fhir[type].createResource(t, parseJsonString(document), system); });
  }

  assert(refused("Patient", `{"resourceType":"Patient"}`), "a name is required");
  assert(refused("Patient", `{"resourceType":"Observation"}`));
  assert(refused("Patient", `{"resourceType":"Patient","name":[{"family":"A"}],"birthdate":"1984"}`), "misspelled element");
  assert(refused("Patient", `{"resourceType":"Patient","name":[{"family":"A"}],"gender":"M"}`));
  assert(refused("Patient", `{"resourceType":"Patient","name":[{"family":"A"}],"birthDate":"2999-01-01"}`), "the future");
  assert(refused("Patient", `{"resourceType":"Patient","name":{"family":"A"}}`), "a list is needed");
  with (c.ports) {
    patients.create(createCommand(t, system, "a", person("A")));
    patients.create(createCommand(t, system, "b", person("B")));
    InputOf!Encounter e;
    e.patientId = "a";
    e.status = "in-progress";
    e.encounterClass = "AMB";
    e.startsAt = "2026-05-02T08:00:00Z";
    encounters.create(createCommand(t, system, "ea", e));
    e.endsAt = "2026-05-01";
    assert(failsWith(HealthFhirErrorKind.invalid, () { encounters.create(createCommand(t, system, "", e)); }), "end before start");
    auto o = potassium("b", "4.1");
    o.encounterId = "ea";
    assert(failsWith(HealthFhirErrorKind.ruleViolation, () { observations.create(createCommand(t, system, "", o)); }));
    o.patientId = "a";
    observations.create(createCommand(t, system, "oa", o));
    o.patientId = "b";
    assert(failsWith(HealthFhirErrorKind.invalid, () { observations.update(updateCommand(t, system, "oa", o, "patientId")); }));
    auto document = fhir["Observation"].read(t, "oa", system).resource;
    document["subject"]["reference"] = "Patient/b";
    assert(failsWith(HealthFhirErrorKind.invalid, () { fhir["Observation"].saveResource(t, "oa", document, "", system); }));
    InputOf!Organization org;
    org.name = "Clinic";
    organizations.create(createCommand(t, system, "clinic", org));
    org.name = "Ward";
    org.partOfId = "clinic";
    organizations.create(createCommand(t, system, "ward", org));
    org.partOfId = "ward";
    assert(failsWith(HealthFhirErrorKind.ruleViolation, () {
        organizations.update(updateCommand(t, system, "clinic", org, "partOfId"));
      }), "no cycles");
    InputOf!MedicationRequest m;
    m.patientId = "a";
    m.status = "active";
    m.intent = "order";
    assert(failsWith(HealthFhirErrorKind.invalid, () { medicationRequests.create(createCommand(t, system, "", m)); }));
    m.medicationText = "Aspirin";
    m.doNotPerform = true;
    medicationRequests.create(createCommand(t, system, "m", m));
    assert(fhir["MedicationRequest"].read(t, "m", system).resource["doNotPerform"].get!bool);
  }
  // the audit log tells ids and field names, never names or results
  foreach (entry; c.ports.auditLog.list(t))
    assert(!(entry.details ~ entry.message).canFind("Potassium") && !entry.details.canFind("Aspirin"), entry.details);
}

/// Scopes: Read reads, Write maintains patients and records, Manage master data and deletions.
unittest {
  auto c = newContainer();
  auto viewer = as("vic", "Read"), clinician = as("clara", "Write"), steward = as("stu", "Manage"), nobody = Caller.withScopes("x", []);
  with (c.ports) {
    assert(failsWith(HealthFhirErrorKind.forbidden, () { patients.create(createCommand(t, viewer, "a", person("A"))); }));
    patients.create(createCommand(t, clinician, "a", person("A")));
    InputOf!Practitioner d;
    d.family = "Doctor";
    assert(failsWith(HealthFhirErrorKind.forbidden, () { practitioners.create(createCommand(t, clinician, "d", d)); }));
    practitioners.create(createCommand(t, steward, "d", d));
    assert(failsWith(HealthFhirErrorKind.forbidden, () { patients.remove(t, PatientId("a"), clinician); }));
    assert(failsWith(HealthFhirErrorKind.forbidden, () { fhir["Patient"].read(t, "a", nobody); }));
    assert(failsWith(HealthFhirErrorKind.forbidden, () { fhir["Patient"].search(t, null, false, 10, nobody); }));
    auto document = fhir["Patient"].read(t, "a", viewer).resource;
    assert(failsWith(HealthFhirErrorKind.forbidden, () { fhir["Patient"].saveResource(t, "a", document, "", viewer); }));
    patients.remove(t, PatientId("a"), steward);
  }
}

/// FHIR search: parameters over several resources, order and paging.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  seedDemoData(c.ports, t, UserId("demo"), clock.now);
  string[] find(string type, string query) {
    return idsOf(c.ports.fhir[type].search(t, fhirParametersOf(query), false, 100, system));
  }

  assert(find("Patient", "name=must&_sort=birthdate") == ["max", "erika"], find("Patient", "name=must&_sort=birthdate").to!string);
  assert(find("Patient", "name=muller") == ["lieschen"] && find("Patient", "active=false") == ["archived"]);
  assert(find("Patient", "birthdate=ge1990&gender=female").length == 2);
  assert(find("Observation", "patient=john&code=http://loinc.org|2823-3&_sort=-date").length == 2);
  assert(find("Observation", "component-code=8480-6").length == 2 && find("Observation", "code=2823-3&value-quantity=gt6").length == 1);
  assert(find("Encounter", "status=in-progress,arrived").length == 2 && find("Condition", "patient=Patient/erika").length == 2);
  assert(find("MedicationRequest", "medication=Medication/ramipril-5") == ["erika-ramipril"]);
  auto page = c.ports.fhir["Observation"].search(t, fhirParametersOf("_count=4&_offset=4"), false, 100, system);
  assert(page.total == 14 && page.entries.length == 4 && page.offset == 4, page.total.to!string);
  assert(c.ports.fhir["Observation"].search(t, fhirParametersOf("_summary=count"), false, 100, system).entries.length == 0);
}

/// Multi tenancy: onboarding, isolation, plan quotas, suspension and offboarding.
unittest {
  auto c = newContainer();
  auto provider = c.ports.tenants.provider;
  auto admin = as("root", "Admin");
  TenantInput i;
  i.name = "Practice Doe";
  i.plan = "free";
  i.adminUser = "boss";
  i.adminPassword = "practice password 1";
  i.maxPatients = 2;
  i.maxRecords = 1;
  assert(failsWith(HealthFhirErrorKind.forbidden, () { c.ports.tenants.create(createCommand(t, admin, "doe", i)); }), "provider only");
  assert(failsWith(HealthFhirErrorKind.forbidden, () {
      c.ports.tenants.create(createCommand(provider, as("x", "Manage"), "doe", i));
    }));
  c.ports.tenants.create(createCommand(provider, admin, "doe", i));
  auto doe = TenantId("doe");
  LoginRequest login;
  login.tenantId = doe;
  login.username = "boss";
  login.password = "practice password 1";
  assert(c.ports.authentication.login(login).scopes == ["Read", "Write", "Manage", "Admin"]);

  c.ports.patients.create(createCommand(doe, system, "a", person("A")));
  c.ports.patients.create(createCommand(doe, system, "b", person("B")));
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { c.ports.patients.create(createCommand(doe, system, "c", person("C"))); }));
  c.ports.observations.create(createCommand(doe, system, "o", potassium("a", "4")));
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () {
      c.ports.observations.create(createCommand(doe, system, "", potassium("a", "4")));
    }));
  assert(c.ports.notifications.list(doe, as("boss", "Admin"), "en").count!(n => n.kind == "quota") == 2);
  // the data of one tenant is invisible to the others
  assert(c.ports.patients.list(t, system).length == 0);
  assert(failsWith(HealthFhirErrorKind.notFound, () { c.ports.fhir["Patient"].read(t, "a", system); }));
  assert(failsWith(HealthFhirErrorKind.invalid, () { c.ports.observations.create(createCommand(t, system, "", potassium("a", "4"))); }));

  TenantInput change;
  change.status = "suspended";
  c.ports.tenants.update(updateCommand(provider, admin, "doe", change, "status"));
  assert(!c.ports.tenants.isActive(doe) && !c.ports.tenants.activeTenants.canFind("doe"));
  assert(failsWith(HealthFhirErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  c.ports.tenants.remove(provider, TenantEntryId("doe"), admin);
  assert(c.ports.patients.list(doe, system).length == 0 && c.ports.users.listUsers(doe).length == 0);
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
  r.password = "clinician password";
  r.roles = ["Clinician"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(HealthFhirErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "clinician password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Write"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Write"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dana");
  profile.language = "de";
  profile.displayName = "Dana Clinician";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Clinician");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new clinician password";
  assert(failsWith(HealthFhirErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "clinician password";
  pw.newPassword = "clinician password";
  assert(failsWith(HealthFhirErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      HealthFhirErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new clinician password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new clinician password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(HealthFhirErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new clinician password";
  assert(failsWith(HealthFhirErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Clinician"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Write"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Write"), role.scopes.to!string);
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, computed properties, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;
  RequestContext clinician = viewer;
  clinician.userId = "clara";
  clinician.scopes = ["Read", "Write"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto ada = Json(["id": Json("ada"), "family": Json("Lovelace"), "givenNames": Json("Ada"), "displayName": Json("forged")]);
  assert(status(() { c.engine.create(viewer, "Patients", ada); }) == 403);
  auto row = c.engine.create(clinician, "Patients", ada);
  assert(row["displayName"].get!string == "Lovelace, Ada" && row["revision"].get!long == 1, "computed properties are dropped");
  assert(parseJsonString(row["content"].get!string)["resourceType"].get!string == "Patient");
  assert(status(() { c.engine.create(clinician, "Patients", Json(["family": Json("Y"), "color": Json("red")])); }) == 400);
  c.engine.create(clinician, "Observations", Json(["id": Json("k"), "patientId": Json("ada"), "status": Json("final"), "name": Json(
      "Potassium"), "value": Json("6.8"), "unit": Json("mmol/L"), "interpretation": Json("HH")]));
  auto listed = c.engine.query(viewer, "Observations", ["$filter": "patientId eq 'ada' and critical eq true"]);
  assert(listed.total == 1 && listed.rows[0]["patientName"].get!string == "Lovelace, Ada"
      && listed.rows[0]["result"].get!string == "6.8 mmol/L" && listed.rows[0]["content"].type == Json.Type.null_);
  assert(c.engine.query(viewer, "Observations", ["$search": "lovelace"]).total == 1);
  assert(status(() { c.engine.query(clinician, "Users", null); }) == 403);
  assert(status(() { c.engine.remove(clinician, "Patients", "ada"); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["patients"].get!long == 1 && stats["criticalObservationsLast7d"].get!long == 1 && stats["records"].get!long == 1,
    stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(clinician, "Patients", Json(["id": Json("x"), "birthDate": Json("1984")]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 400 && e.msg == "Nachname ist erforderlich", e.msg);
}

/// Notifications and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  seedDemoData(c.ports, t, UserId("demo"), clock.now);
  auto vic = as("vic", "Read");
  auto notes = c.ports.notifications.list(t, vic, "de");
  assert(notes[0].kind == "criticalResult" && notes[0].title == "Kritischer Befund: Doe, John" && notes[0].patientId == "john"
      && notes[0].description == "Potassium: 6.7 mmol/L (kritisch hoch)", notes[0].to!string);
  assert(notes[1].kind == "expiredMedication" && notes[1].targetId == "salbutamol");
  assert(notes.any!(n => n.kind == "change") && !c.ports.notifications.list(t, as("demo", "Read"), "en").any!(n => n.kind == "change"));
  clock.advance(8 * 86_400);
  assert(!c.ports.notifications.list(t, vic, "en").any!(n => n.kind == "criticalResult"));

  auto hits = c.ports.search.search(t, "erika mustermann", 20, vic);
  assert(hits.length == 1 && hits[0].type == "patient" && hits[0].id == "erika" && hits[0].score == 100, hits.to!string);
  auto potassium = c.ports.search.search(t, "potassium", 20, vic);
  assert(potassium.count!(h => h.type == "observation") == 2 && potassium.all!(h => h.patientId == "john"));
  assert(c.ports.search.search(t, "metformin", 20, vic).map!(h => h.type).array == ["medication", "medicationRequest"]);
  assert(!c.ports.search.search(t, "administrator", 20, vic).any!(h => h.type == "role"));
  assert(c.ports.search.search(t, "administrator", 20, as("root", "Admin")).any!(h => h.type == "role"));
}

/// Demo data, statistics, capabilities and housekeeping.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.patients == 7 && r.organizations == 4 && r.medications == 5 && r.records == 31, resultJson(r).toString);
  assert(failsWith(HealthFhirErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.activePatients == 6 && s.openEncounters == 2 && s.expiredMedications == 1 && s.records == 31
      && s.criticalObservationsLast7d == 1 && s.activeConditions == 5, s.to!string);
  assert(capabilitiesJson("memory", "jwt", c.config.policy)["builtInRoles"].length == 4);
  clock.advance(100 * 86_400);
  assert(c.ports.housekeeping.run(t, UserId("system")).logEntries > 0);
  assert(c.ports.statistics.compute(t).records == 31, "clinical data stays");
}
