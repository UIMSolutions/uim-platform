/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintains the FHIR resources: one interactor for all types, driven by the
/// entity declarations and the mapping tables. Changes come as attributes
/// (IManageFhir) or as complete FHIR documents (IFhirResource); either way the
/// document and the attributes stay in step.
module uim.platform.health_fhir.application.usecases.resources;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

class ManageFhirUseCase(E) : ResourceInteractor!(E, IdOf!E, InputOf!E), IManageFhir!E, IFhirResource {
  this(HealthFhirRepositories repos, IClock clock, IAuditTrail audit, IHealthFhirUnitOfWork unitOfWork, HealthFhirPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IHealthFhirRepository!(E, IdOf!E) store() {
    return __traits(getMember, repos, memberOf!E);
  }

  protected override string term() {
    return termOf!E;
  }

  protected override string eventPrefix() {
    return termOf!E;
  }

  protected override string writeScope() {
    return isClinical!E ? editScope : manageScope;
  }

  protected override string[] immutableAttributes() {
    return is(E == Patient) ? null : ["patientId"]; // a record of the wrong patient is marked entered-in-error
  }

  protected override InputOf!E toInput(const E e) {
    return inputOf!(InputOf!E)(e);
  }

  protected override void fromInput(TenantId t, ref E e, InputOf!E input, bool creating, const Caller caller) {
    assignInput(e, input);
    e.validate();
    auto document = applyAttributes(e, documentOf(e), creating);
    extractAttributes(e, document);
    setDocument(e, document);
    if (!creating)
      e.revision++;
  }

  private void setDocument(ref E e, Json document) {
    auto text = document.toString;
    if (text.length > maxJsonBytes)
      throw HealthFhirException.invalid("error.tooLarge", E.stringof, maxJsonBytes.to!string);
    e.content = text;
  }

  // ── rules ───────────────────────────────────────────────────────────────

  protected override void check(TenantId t, const E e) {
    e.validate();
    static foreach (name; referenceNames!E) {{
      alias R = EntityOfId!(typeof(__traits(getMember, E.init, name)));
      auto id = __traits(getMember, e, name);
      if (!id.isNull && !__traits(getMember, repos, memberOf!R).existsById(t, id))
        throw HealthFhirException.invalid("error.unknownReference", "@field." ~ name, id.value);
    }}
    static if (__traits(hasMember, E, "encounterId"))
      if (!e.encounterId.isNull && repos.encounters.findById(t, e.encounterId).patientId != e.patientId)
        throw HealthFhirException.ruleViolation("rule.encounterPatient", e.encounterId.value, e.patientId.value);
    static if (__traits(hasMember, E, "birthDate"))
      if (fhirTimeStart(e.birthDate) > now)
        throw HealthFhirException.invalid("error.birthDateFuture", e.birthDate);
    static if (is(E == Organization)) {
      OrganizationId parent = e.partOfId;
      for (int level; !parent.isNull; level++) {
        if (parent == e.id || level > 100)
          throw HealthFhirException.ruleViolation("rule.organizationCycle", e.label);
        parent = repos.organizations.findById(t, parent).partOfId;
      }
    }
  }

  protected override void beforeSave(TenantId t, ref E e, bool creating, const string[] changed, const Caller caller) {
    if (!creating)
      return;
    auto quota = tenantQuotaOf(t);
    static if (is(E == Patient)) {
      if (TenantQuota.exceeded(quota.patients, repos.patients.countAll(t)))
        throw HealthFhirException.ruleViolation("rule.quotaPatients", t.value, quota.patients.to!string);
    } else static if (isClinical!E)
      if (quota.records > 0 && TenantQuota.exceeded(quota.records, countRecords(repos, t)))
        throw HealthFhirException.ruleViolation("rule.quotaRecords", t.value, quota.records.to!string);
  }

  /// A resource that others refer to stays.
  protected override Json beforeRemove(TenantId t, const E e, const Caller caller) {
    static foreach (Other; FhirEntities)
      static foreach (name; referenceNames!Other)
        static if (is(typeof(__traits(getMember, Other.init, name)) == IdOf!E)) {{
          auto n = __traits(getMember, repos, memberOf!Other).countByReference(t, name, e.id.value);
          if (n)
            throw HealthFhirException.ruleViolation("rule.resourceInUse", "@term." ~ term, e.id.value, n.to!string,
              "@terms." ~ termOf!Other);
        }}
    return Json.emptyObject;
  }

  /// The audit log names no person and no diagnosis: ids and field names only.
  protected override Json auditData(const E e) {
    auto j = Json.emptyObject;
    static if (is(E == Organization) || is(E == Medication))
      j["name"] = e.name;
    else static if (__traits(hasMember, E, "patientId"))
      j["patientId"] = e.patientId.value;
    return j;
  }

  // ── attributes ──────────────────────────────────────────────────────────

  override E create(CreateCommand!(InputOf!E) c) {
    c.caller.require(writeScope);
    return super.create(c);
  }

  override E update(UpdateCommand!(InputOf!E) c) {
    c.caller.require(writeScope);
    return super.update(c);
  }

  override void remove(TenantId t, IdOf!E id, const Caller caller) {
    caller.require(manageScope);
    super.remove(t, id, caller);
  }

  // ── FHIR documents ──────────────────────────────────────────────────────

  string resourceType() {
    return E.stringof;
  }

  FhirRecord read(TenantId t, string id, const Caller caller) {
    caller.require(readScope);
    return recordOf(get(t, IdOf!E(id), caller));
  }

  FhirSearchResult search(TenantId t, const FhirParameter[] parameters, bool lenient, size_t maxCount, const Caller caller) {
    caller.require(readScope);
    auto query = parseFhirQuery(E.stringof, parameters, lenient, maxCount);
    static if (__traits(hasMember, E, "patientId"))
      auto candidates = query.patientId.length ? store.findByReference(t, "patientId", query.patientId) : store.findAll(t);
    else
      auto candidates = store.findAll(t);
    auto found = query.sorted(candidates.map!(e => recordOf(e)).filter!(r => query.matches(r.resource)).array);
    FhirSearchResult r;
    r.total = found.length;
    r.count = query.count;
    r.offset = query.offset;
    r.countOnly = query.countOnly;
    r.used = query.used;
    if (!r.countOnly && r.offset < found.length)
      r.entries = found[r.offset .. min(r.offset + r.count, $)];
    return r;
  }

  FhirRecord createResource(TenantId t, Json resource, const Caller caller) {
    caller.require(writeScope);
    return write(t, newResourceId(), resource, E.init, caller);
  }

  FhirRecord saveResource(TenantId t, string id, Json resource, string ifMatch, const Caller caller) {
    caller.require(writeScope);
    requireFhirId(id);
    if (!resource.isObject || "id" !in resource || resource["id"].type != Json.Type.string || resource["id"].get!string != id)
      throw HealthFhirException.invalid("error.resourceId", id);
    auto before = store.findById(t, IdOf!E(id));
    requireVersion(before, ifMatch);
    return write(t, id, resource, before, caller);
  }

  void removeResource(TenantId t, string id, string ifMatch, const Caller caller) {
    caller.require(manageScope);
    if (ifMatch.length)
      requireVersion(get(t, IdOf!E(id), caller), ifMatch);
    remove(t, IdOf!E(id), caller);
  }

  FhirRecord[] ofPatient(TenantId t, string patientId, const Caller caller) {
    caller.require(readScope);
    static if (__traits(hasMember, E, "patientId"))
      return store.findByReference(t, "patientId", patientId).map!(e => recordOf(e)).array;
    else
      return null;
  }

  private static FhirRecord recordOf(const E e) {
    return FhirRecord(E.stringof, e.id.value, e.revision, e.updatedAt.toStdTime, fhirResource(e));
  }

  private static void requireVersion(const E e, string expected) {
    if (expected.length && (e.isNull || e.revision.to!string != expected))
      throw HealthFhirException.conflict(versionConflict, E.stringof ~ "/" ~ e.id.value, expected,
        e.isNull ? "-" : e.revision.to!string);
  }

  private FhirRecord write(TenantId t, string id, Json resource, E before, const Caller caller) {
    requireResource(resource, E.stringof);
    auto creating = before.isNull;
    auto e = before;
    if (creating)
      stampCreated!(E, IdOf!E)(e, t, caller.user, id, nextTime);
    else {
      e.revision++;
      stampUpdated(e, caller.user, now);
    }
    auto document = storedDocument(resource);
    extractAttributes(e, document);
    setDocument(e, document);
    string[] changed;
    if (!creating)
      foreach (f; fhirFields!E)
        if (attributeText(e, f.name) != attributeText(before, f.name))
          changed ~= f.name;
    if (changed.canFind("patientId"))
      throw HealthFhirException.invalid("error.immutable", "subject", id);
    check(t, e);
    beforeSave(t, e, creating, changed, caller);
    store.save(e);
    auto data = auditData(e);
    if (!creating)
      data["fields"] = changed.join(",");
    emit(eventPrefix ~ (creating ? ".created" : ".updated"), t, caller.user, id, data);
    auto r = recordOf(e);
    r.created = creating;
    return r;
  }
}

/// Message key of a failed If-Match (HTTP 412).
enum string versionConflict = "error.versionConflict";

/// The attributes of an entity that refer to other resources.
template referenceNames(E) {
  import std.traits : FieldNameTuple;

  private enum bool isReference(string name) = name != "id" && isResourceId!(typeof(__traits(getMember, E.init, name)));
  alias referenceNames = Filter!(isReference, FieldNameTuple!E);
}

/// The clinical records of a tenant (quota): everything about patients except the patients.
size_t countRecords(HealthFhirRepositories repos, TenantId t) {
  size_t n;
  static foreach (E; FhirEntities)
    static if (isClinical!E && !is(E == Patient))
      n += __traits(getMember, repos, memberOf!E).countAll(t);
  return n;
}
