/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references and
/// the generic resource interactor (create / PATCH / get / list / delete
/// with validation, immutable attributes, scope checks and audit entries).
module uim.platform.logistic_management.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct LgmPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  long logRetentionDays = 30; /// audit log entries are purged afterwards
  long cancelledRetentionDays = 90; /// cancelled documents are removed afterwards (0 = keep)
}

/// API name of an input member ("version_" → "version": D keywords).
string apiName(string member) pure {
  return member.length > 1 && member[$ - 1] == '_' ? member[0 .. $ - 1] : member;
}

/// Actor of the worker and of the start-up.
enum string systemActor = "system";

/// Return the entity or throw notFound (term: catalog term key).
T required(T)(T entity, string term, lazy string id) {
  if (entity.isNull)
    throw LgmException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw LgmException.invalid("error.required", "@field.tenant");
  entity.id = TId(id);
  entity.tenantId = tenantId;
  entity.createdAt = now;
  entity.updatedAt = now;
  entity.createdBy = actor;
  entity.updatedBy = actor;
}

/// Refresh the audit fields of a changed entity.
void stampUpdated(E)(ref E entity, UserId actor, long now) {
  entity.updatedAt = now;
  entity.updatedBy = actor;
}

/// Trimmed, de-duplicated, non-empty list entries (transport modes, roles).
string[] cleanList(const string[] values) {
  string[] result;
  foreach (v; values) {
    auto s = v.strip;
    if (s.length && !result.canFind(s))
      result ~= s;
  }
  return result;
}

/// Base class of all interactors: repositories, clock, audit trail, unit of work and policy.
abstract class LgmInteractor {
  protected LgmRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected ILgmUnitOfWork unitOfWork;
  protected LgmPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateLgmUnitOfWork;
    this.policy = policy;
  }

  protected long now() {
    return clock.now();
  }

  /// A creation time after the previous one of this interactor (stable order).
  protected long nextTime() {
    auto at = now;
    if (at <= lastTime)
      at = lastTime + 1;
    lastTime = at;
    return at;
  }

  protected void emit(string type, TenantId t, UserId actor, string subject, Json data = Json.emptyObject) {
    audit.record(type, t, actor, subject, data);
  }

  protected void batch(scope void delegate() @safe work) {
    unitOfWork.batch(work);
  }

  // ── references ─────────────────────────────────────────────────────────
  protected Carrier carrierOf(TenantId t, string id) {
    return required(repos.carriers.findById(t, CarrierId(id.strip)), "carrier", id.strip);
  }

  protected Location locationOf(TenantId t, string id, string field = "locationId") {
    auto l = id.strip;
    if (l.length == 0)
      throw LgmException.invalid("error.required", "@field." ~ field);
    return required(repos.locations.findById(t, LocationId(l)), "location", l);
  }

  /// A location for new documents: it must be active.
  protected Location activeLocationOf(TenantId t, string id, LocationId current, string field = "locationId") {
    auto l = locationOf(t, id, field);
    if (!l.isActive && l.id != current)
      throw LgmException.ruleViolation("rule.locationInactive", l.id.value);
    return l;
  }

  protected FreightOrder freightOrderOf(TenantId t, string id) {
    return required(repos.freightOrders.findById(t, FreightOrderId(id.strip)), "freightOrder", id.strip);
  }

  protected Shipment shipmentOf(TenantId t, string id) {
    return required(repos.shipments.findById(t, ShipmentId(id.strip)), "shipment", id.strip);
  }

  protected Delivery deliveryOf(TenantId t, string id) {
    auto d = id.strip;
    if (d.length == 0)
      throw LgmException.invalid("error.required", "@field.deliveryId");
    return required(repos.deliveries.findById(t, DeliveryId(d)), "delivery", d);
  }

  protected WarehouseOrder warehouseOrderOf(TenantId t, string id) {
    auto o = id.strip;
    if (o.length == 0)
      throw LgmException.invalid("error.required", "@field.warehouseOrderId");
    return required(repos.warehouseOrders.findById(t, WarehouseOrderId(o)), "warehouseOrder", o);
  }
}

/// ISO date or timestamp → std time; a date as end of validity means the
/// end of that day ("2026-12-31" → 2026-12-31T23:59:59.9999999Z).
long validityTime(string text, string field, bool end = false) {
  auto t = text.strip;
  auto value = parseIsoTime(t, field);
  if (end && t.length == 10 && value != 0)
    value = plusDays(value, 1) - 1;
  return value;
}

/// std time → ISO date (whole days) or timestamp (for the API).
string validityText(long stdTime, bool end = false) {
  if (stdTime <= 0)
    return "";
  auto probe = end ? stdTime + 1 : stdTime;
  if (probe % hnsecsPerDayL == 0)
    return isoDateText(stdTime);
  return isoTimeText(stdTime);
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (owner, state).
abstract class ResourceInteractor(TEntity, TId, TInput) : LgmInteractor, IManageResource!(TEntity, TId, TInput) {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract ILgmRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("carrier", "delivery", …; messages)
  protected abstract string term();
  /// "carrier" (audit entries)
  protected abstract string eventPrefix();
  protected abstract TInput toInput(const TEntity e);
  /// Map (parse, check references); creating = false for updates.
  protected abstract void fromInput(TenantId t, ref TEntity e, TInput input, bool creating, const Caller caller);

  /// Input members that cannot change after creation.
  protected string[] immutableAttributes() {
    return null;
  }

  /// May the caller see the entity (default: yes)?
  protected bool visible(const TEntity e, const Caller caller) {
    return true;
  }

  /// The scope that creates, changes and deletes (Plan or Configure).
  protected abstract string writeScope();

  /// May the caller create, change or delete the entity? Throws forbidden /
  /// ruleViolation (default: the write scope).
  protected void authorizeWrite(TenantId t, const TEntity e, const Caller caller) {
    caller.require(writeScope);
  }

  /// Validation of the entity (default: e.validate()).
  protected void check(TenantId t, const TEntity e) {
    static if (__traits(compiles, e.validate()))
      e.validate();
  }

  /// Checks after mapping and validation, before saving (cross-entity rules).
  protected void beforeSave(TenantId t, ref TEntity e, bool creating, const string[] changed, const Caller caller) {
  }

  /// Follow-up writes of a new entity (inside the batch of the creation).
  protected void afterCreate(TenantId t, ref TEntity e, const Caller caller) {
  }

  /// Reference checks and cascades (inside the batch of the removal);
  /// returns the audit data of the removal (e.g. cascaded counts).
  protected Json beforeRemove(TenantId t, const TEntity e, const Caller caller) {
    return Json.emptyObject;
  }

  TEntity create(CreateCommand!TInput c) {
    auto id = idOrNew(c.id, "id");
    if (store.existsById(c.tenantId, TId(id)))
      throw LgmException.exists(term, id);
    TInput input;
    c.input.applyTo(input);
    TEntity e;
    stampCreated!(TEntity, TId)(e, c.tenantId, c.caller.user, id, nextTime);
    fromInput(c.tenantId, e, input, true, c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    check(c.tenantId, e);
    beforeSave(c.tenantId, e, true, c.input.fields, c.caller);
    batch(() {
      store.save(e);
      afterCreate(c.tenantId, e, c.caller);
    });
    emit(eventPrefix ~ ".created", c.tenantId, c.caller.user, id);
    return e;
  }

  TEntity update(UpdateCommand!TInput c) @trusted {
    auto e = get(c.tenantId, TId(c.id), c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    auto before = toInput(e);
    auto after = before;
    c.changes.applyTo(after);
    auto fixed = immutableAttributes;
    string[] changed;
    static foreach (name; FieldNameTuple!TInput) {
      if (__traits(getMember, after, name) != __traits(getMember, before, name)) {
        if (fixed.canFind(name))
          throw LgmException.invalid("error.immutable", apiName(name), c.id);
        changed ~= name;
      }
    }
    fromInput(c.tenantId, e, after, false, c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    check(c.tenantId, e);
    beforeSave(c.tenantId, e, false, changed, c.caller);
    stampUpdated(e, c.caller.user, now);
    store.save(e);
    emit(eventPrefix ~ ".updated", c.tenantId, c.caller.user, c.id, Json([
        "fields": Json(changed.map!apiName.join(","))
      ]));
    return e;
  }

  TEntity get(TenantId t, TId id, const Caller caller) {
    auto e = store.findById(t, id);
    if (e.isNull || !visible(e, caller))
      throw LgmException.notFound(term, id.value);
    return e;
  }

  TEntity[] list(TenantId t, const Caller caller) {
    return store.findAll(t).filter!(e => visible(e, caller)).array;
  }

  void remove(TenantId t, TId id, const Caller caller) {
    auto e = get(t, id, caller);
    authorizeWrite(t, e, caller);
    Json data;
    batch(() {
      data = beforeRemove(t, e, caller);
      store.removeById(t, id);
    });
    emit(eventPrefix ~ ".deleted", t, caller.user, id.value, data);
  }
}

/// Unique short codes (carriers, locations): another entity
/// with the same code (case insensitive) is a conflict.
void requireUniqueCode(E)(E[] others, const E e, string term) {
  import std.uni : icmp;

  if (e.code.length == 0)
    return;
  foreach (o; others)
    if (o.id != e.id && icmp(o.code, e.code) == 0)
      throw LgmException.conflict("rule.codeExists", "@term." ~ term, e.code);
}

/// Unique document numbers per tenant (case sensitive; numbers are upper case).
void requireUniqueNumber(E)(E[] others, const E e, string term) {
  foreach (o; others)
    if (o.id != e.id && o.number == e.number)
      throw LgmException.conflict("rule.numberExists", "@term." ~ term, e.number);
}

/// The requested number (upper case) or the next of the number range.
string documentNumber(E)(string requested, E[] existing, string prefix) {
  auto n = requested.strip.toUpper;
  if (n.length)
    return n;
  return nextDocumentNumber(prefix, existing.map!(x => x.number).array);
}

/// Documents can be deleted while new or cancelled.
void requireDeletable(E)(E status, E initial, E cancelled, string term, string id) if (is(E == enum)) {
  if (status != initial && status != cancelled)
    throw LgmException.ruleViolation("rule.notDeletable", "@term." ~ term, id, cast(string) status);
}

/// Planning data change only in the changeable statuses of a document.
void requireChangeable(E)(bool changeable, E status, string term, string id) if (is(E == enum)) {
  if (!changeable)
    throw LgmException.ruleViolation("rule.notChangeable", "@term." ~ term, id, cast(string) status);
}

///
unittest {
  assert(apiName("version_") == "version" && apiName("name") == "name");
  assert(cleanList([" a", "b ", "a", ""]) == ["a", "b"]);
  auto end = validityTime("2026-12-31", "dueAt", true);
  assert(isoTimeText(end) == "2026-12-31T23:59:59Z" && validityText(end, true) == "2026-12-31");
  assert(validityText(validityTime("2026-01-01", "plannedDate")) == "2026-01-01" && validityTime("", "plannedDate") == 0);
  assert(validityText(validityTime("2026-01-01T08:30:00Z", "plannedDeparture")) == "2026-01-01T08:30:00Z");
  assert(documentNumber("fo-9", cast(FreightOrder[])[], "FO-") == "FO-9");
  FreightOrder f;
  f.number = "FO-000004";
  assert(documentNumber("", [f], "FO-") == "FO-000005");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      requireDeletable(DeliveryStatus.packed, DeliveryStatus.created, DeliveryStatus.cancelled, "delivery", "d1");
    }));
  requireDeletable(DeliveryStatus.cancelled, DeliveryStatus.created, DeliveryStatus.cancelled, "delivery", "d1");
}
