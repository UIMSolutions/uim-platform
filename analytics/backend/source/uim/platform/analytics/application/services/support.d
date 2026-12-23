/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references and
/// the generic resource interactor (create / PATCH / get / list / delete
/// with validation, immutable attributes, scope checks and audit entries).
module uim.platform.analytics.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct AnalyticsPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  long logRetentionDays = 30; /// audit log entries are purged afterwards
  long connectionCheckSeconds = 3600; /// the housekeeping checks connections again afterwards
  long staleDraftDays = 30; /// drafts unchanged for longer are reported to their creator
  string providerTenant = "default"; /// the tenant that holds the tenant registry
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
    throw AnalyticsException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw AnalyticsException.invalid("error.required", "@field.tenant");
  entity.id = TId(id);
  entity.tenantId = tenantId;
  entity.createdAt = now.toSysTime;
  entity.updatedAt = entity.createdAt;
  entity.createdBy = actor;
  entity.updatedBy = actor;
}

/// Refresh the audit fields of a changed entity.
void stampUpdated(E)(ref E entity, UserId actor, long now) {
  entity.updatedAt = now.toSysTime;
  entity.updatedBy = actor;
}

/// Trimmed, de-duplicated, non-empty list entries (references, labels, roles).
string[] cleanList(const string[] values) {
  string[] result;
  foreach (v; values) {
    auto s = v.strip;
    if (s.length && !result.canFind(s))
      result ~= s;
  }
  return result;
}

/// Copy an input onto an entity: members of the same name; texts are
/// trimmed, enumerations parsed (empty: the default of the entity), ids and
/// lists cleaned. Members the entity does not have are skipped.
void copyInput(E, I)(const I input, ref E entity) @trusted {
  static foreach (name; FieldNameTuple!I) {
    static if (__traits(hasMember, E, name)) {
      {
        alias M = typeof(__traits(getMember, entity, name));
        auto v = __traits(getMember, input, name);
        static if (is(M == enum))
          __traits(getMember, entity, name) = parseDomainEnumOr!M(v, __traits(getMember, E.init, name), apiName(name));
        else static if (is(M == struct))
          __traits(getMember, entity, name) = M(v.strip);
        else static if (is(M == string[]))
          __traits(getMember, entity, name) = cleanList(v);
        else static if (is(M == string))
          __traits(getMember, entity, name) = v.strip;
        else
          __traits(getMember, entity, name) = v;
      }
    }
  }
}

/// The input that describes an entity (the reverse of copyInput).
I inputOf(I, E)(const E entity) @trusted {
  I input;
  static foreach (name; FieldNameTuple!I) {
    static if (__traits(hasMember, E, name)) {
      {
        alias M = typeof(__traits(getMember, entity, name));
        static if (is(M == enum) || is(M : const(string)))
          __traits(getMember, input, name) = cast(string) __traits(getMember, entity, name);
        else static if (is(M == struct))
          __traits(getMember, input, name) = __traits(getMember, entity, name).value;
        else static if (is(M : const(string[])))
          __traits(getMember, input, name) = __traits(getMember, entity, name).dup;
        else
          __traits(getMember, input, name) = __traits(getMember, entity, name);
      }
    }
  }
  return input;
}

/// Base class of all interactors: repositories, clock, audit trail, unit of work and policy.
abstract class AnalyticsInteractor {
  protected AnalyticsRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IAnalyticsUnitOfWork unitOfWork;
  protected AnalyticsPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateAnalyticsUnitOfWork;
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

  // ── multi tenancy ──────────────────────────────────────────────────────

  /// The registry entry of a tenant (TenantEntry.init if not registered).
  protected TenantEntry tenantEntryOf(TenantId t) {
    if (t.value == policy.providerTenant)
      return TenantEntry.init;
    return repos.tenants.findById(TenantId(policy.providerTenant), TenantEntryId(t.value));
  }

  /// The quotas of a tenant (unregistered tenants are unlimited).
  protected TenantQuota tenantQuotaOf(TenantId t) {
    auto e = tenantEntryOf(t);
    return e.isNull ? TenantQuota.init : e.quota;
  }
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (owner, state).
abstract class ResourceInteractor(TEntity, TId, TInput) : AnalyticsInteractor, IManageResource!(TEntity, TId, TInput) {
  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract IAnalyticsRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("connection", "asset", …; messages)
  protected abstract string term();
  /// "connection" (audit entries)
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

  /// The scope that creates, changes and deletes (Manage, Admin).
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
      throw AnalyticsException.exists(term, id);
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
          throw AnalyticsException.invalid("error.immutable", apiName(name), c.id);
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
      throw AnalyticsException.notFound(term, id.value);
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

/// Unique names (case insensitive) of roles.
void requireUniqueName(E)(E[] others, const E e, string term) {
  import std.uni : icmp;

  foreach (o; others)
    if (o.id != e.id && icmp(o.name, e.name) == 0)
      throw AnalyticsException.conflict("rule.nameExists", "@term." ~ term, e.name);
}

///
unittest {
  assert(apiName("version_") == "version" && apiName("name") == "name");
  assert(cleanList([" a", "b ", "a", ""]) == ["a", "b"]);
  AssetInput q;
  q.name = " Revenue ";
  q.kind = "DASHBOARD";
  q.connectionId = "hana";
  q.tags = ["a", " a ", "b"];
  InsightAsset e;
  copyInput(q, e);
  assert(e.name == "Revenue" && e.kind == AssetKind.dashboard && e.connectionId.value == "hana" && e.tags == ["a", "b"]);
  auto back = inputOf!AssetInput(e);
  assert(back.kind == "dashboard" && back.connectionId == "hana" && back.visibility == "team");
  Role x, y;
  x.id = RoleId("x");
  x.name = "Auditor";
  y.id = RoleId("y");
  y.name = "auditor";
  assert(failsWith(AnalyticsErrorKind.conflict, () { requireUniqueName([x], y, "role"); }));
  requireUniqueName([y], y, "role");
}
