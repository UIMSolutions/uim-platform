/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// The FHIR resource types are generated from their entities: the attributes
/// as they are, the references with the name behind them (patientId +
/// patientName) and a few computed facts. "content" is the complete FHIR
/// document (JSON text, only when a single resource is read).
///
/// Entity set scopes (read / write): patients and their records Read / Write,
/// master data Read / Manage — deleting always needs Manage (checked by the use
/// case); users, roles, the audit log and the tenants Admin. Passwords are
/// write-only. Clinical dates keep the precision they were given in and are
/// therefore texts, technical times Edm.DateTimeOffset.
module uim.platform.health_fhir.presentation.odata.model;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.healthfhir";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("roles" + "rolesText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

/// "MedicationRequest" → "MedicationRequests"
enum string entitySetOf(E) = E.stringof ~ "s";

/// "generalPractitionerId" → "generalPractitionerName"
string nameProperty(string reference) pure {
  return reference[0 .. $ - "Id".length] ~ "Name";
}

/// The entity set of a FHIR resource type, from its declaration.
private ODataEntitySetDef resourceSet(E)(ODataServiceModel m, string title, string[] columns, string[] filters) {
  import std.traits : FieldNameTuple;

  string label(string name) {
    return catalogText("en", "field." ~ name);
  }

  auto set = m.entitySet(entitySetOf!E, E.stringof).property("id", Edm.string_, "ID", false);
  string[] computed = ["displayName", "revision", "content"];
  static foreach (name; FieldNameTuple!E)
    static if (isMapped!(E, name)) {
      set.property(name, is(typeof(__traits(getMember, E.init, name)) == bool) ? Edm.boolean : Edm.string_, label(name));
      static if (isResourceId!(typeof(__traits(getMember, E.init, name)))) {
        set.property(nameProperty(name), Edm.string_, label(name));
        computed ~= nameProperty(name);
      }
    }
  static foreach (fact; computedFacts!E) {
    set.property(fact.name, fact.text ? Edm.string_ : Edm.boolean, fact.label);
    computed ~= fact.name;
  }
  set.property("displayName", Edm.string_, "Name").property("revision", Edm.int32, "Version").property("content", Edm.string_,
    "FHIR JSON");
  audited(set.computed(computed)).writable().titled(title, catalogText("en", "terms." ~ termOf!E).capitalize, "displayName", "id")
    .columns(columns).filters(filters).scopes(readScope, isClinical!E ? editScope : manageScope);
  return set;
}

/// A computed property of a resource row (see serializers.resourceRow).
struct ComputedFact {
  string name;
  string label;
  bool text;
}

template computedFacts(E) {
  static if (is(E == Observation))
    enum computedFacts = [ComputedFact("result", "Result", true), ComputedFact("abnormal", "Abnormal"),
        ComputedFact("critical", "Critical")];
  else static if (is(E == Encounter))
    enum computedFacts = [ComputedFact("open", "Open")];
  else static if (is(E == Condition))
    enum computedFacts = [ComputedFact("current", "Current")];
  else static if (is(E == Medication))
    enum computedFacts = [ComputedFact("expired", "Expired")];
  else
    enum ComputedFact[] computedFacts = [];
}

ODataServiceModel healthFhirModel() {
  auto m = new ODataServiceModel(odataNamespace, "HealthFhirService", "Health FHIR");
  // ── FHIR resources ──────────────────────────────────────────────────────
  resourceSet!Patient(m, "Patient", ["displayName", "birthDate", "gender", "identifier", "city", "active"],
    ["gender", "active", "city", "organizationId", "generalPractitionerId"]);
  resourceSet!Practitioner(m, "Practitioner", ["displayName", "qualification", "identifier", "phone", "email", "active"],
    ["qualification", "active"]);
  resourceSet!Organization(m, "Organization", ["displayName", "organizationType", "partOfName", "city", "phone", "active"],
    ["organizationType", "active", "partOfId"]);
  resourceSet!Encounter(m, "Encounter", ["startsAt", "patientName", "encounterClass", "encounterType", "status",
      "practitionerName", "reason"], ["patientId", "status", "encounterClass", "practitionerId", "organizationId"]);
  resourceSet!Condition(m, "Condition", ["displayName", "patientName", "clinicalStatus", "verificationStatus", "severity",
      "onsetAt"], ["patientId", "encounterId", "clinicalStatus", "verificationStatus", "category", "code"]);
  resourceSet!Observation(m, "Observation", ["effectiveAt", "patientName", "displayName", "result", "interpretation", "status"],
    ["patientId", "encounterId", "category", "code", "status", "abnormal", "critical"]);
  resourceSet!Medication(m, "Medication", ["displayName", "code", "form", "manufacturerName", "expiresAt", "status"],
    ["status", "expired", "manufacturerId"]);
  resourceSet!MedicationRequest(m, "Medication Request", ["authoredAt", "patientName", "displayName", "dosage", "status",
      "practitionerName"], ["patientId", "encounterId", "status", "intent", "priority", "medicationId"]);
  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxPatients", Edm.int32, "Max. Patients")
      .property("maxRecords", Edm.int32, "Max. Records")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("patientQuota", Edm.int32, "Patient Quota")
      .property("recordQuota", Edm.int32, "Record Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("patients", Edm.int32, "Patients")
      .property("users", Edm.int32, "Users")
      .computed("patientQuota", "recordQuota", "userQuota", "patients", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "patients", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Data").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["patients", "practitioners", "organizations", "medications", "records"];
enum string[] housekeepingResultNames = ["logEntries"];

/// "observationsLast24h" → "Observations (24 h)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Last7d": " (7 d)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
    }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = healthFhirModel();
  m.validate();
  assert(m.has("MedicationRequests") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Encounters").propertyOf("patientName").computed && !m.find("Encounters").propertyOf("patientId").computed);
  assert(m.find("Patients").propertyOf("content").computed && m.find("Observations").propertyOf("critical").computed);
  assert(statisticLabel("observationsLast24h") == "Observations (24 h)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
