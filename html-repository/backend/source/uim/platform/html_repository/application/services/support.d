/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references and
/// the generic resource interactor (create / PATCH / get / list / delete
/// with validation, immutable attributes, scope checks and audit entries).
module uim.platform.html_repository.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct HtmlRepositoryPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  long logRetentionDays = 30; /// audit log entries are purged afterwards
  long versionRetentionDays = 30; /// archived versions (and their files) are purged afterwards
  long deploymentRetentionDays = 365; /// deployment records are purged afterwards
  string providerTenant = "default"; /// the tenant that holds the tenant registry
  long maxFileBytes = 16 * 1024 * 1024; /// largest file of a version; 0 = unlimited
  long maxTenantFileBytes = 1024L * 1024 * 1024; /// content of a tenant; 0 = unlimited
  long maxArchiveBytes = 64 * 1024 * 1024; /// largest ZIP archive (and its extracted content)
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
    throw HtmlRepositoryException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw HtmlRepositoryException.invalid("error.required", "@field.tenant");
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

/// Base class of all interactors: repositories, clock, audit trail, unit of work and policy.
abstract class HtmlRepositoryInteractor {
  protected HtmlRepositoryRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IHtmlRepositoryUnitOfWork unitOfWork;
  protected HtmlRepositoryPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork, HtmlRepositoryPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateHtmlRepositoryUnitOfWork;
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

  // ── references ─────────────────────────────────────────────────────────

  /// The app host of an id, or notFound.
  protected AppHost hostOf(TenantId t, string id) {
    requireText(id, "appHostId");
    return repos.hosts.findById(t, AppHostId(id)).required("host", id);
  }

  /// The application of an id, or notFound.
  protected HtmlApp appOf(TenantId t, string id) {
    requireText(id, "appId");
    return repos.apps.findById(t, HtmlAppId(id)).required("app", id);
  }

  /// The version of an id, or notFound.
  protected AppVersion versionOf(TenantId t, string id) {
    requireText(id, "versionId");
    return repos.versions.findById(t, AppVersionId(id)).required("version", id);
  }

  /// A draft version (the only state whose files may change), or ruleViolation.
  protected AppVersion editableVersion(TenantId t, string id) {
    auto v = versionOf(t, id);
    if (!v.isEditable)
      throw HtmlRepositoryException.ruleViolation("rule.versionReadOnly", v.versionCode,
        "@versionStatus." ~ cast(string) v.status);
    return v;
  }

  /// Recount the files and bytes of a version (inside the batch of the file change).
  protected AppVersion refreshVersionFacts(TenantId t, AppVersionId id, UserId actor) {
    auto v = repos.versions.findById(t, id);
    if (v.isNull)
      return v;
    auto files = repos.files.findByReference(t, "versionId", id.value);
    auto count = cast(long) files.length;
    auto bytes = files.map!(f => f.size).sum;
    if (count != v.fileCount || bytes != v.totalBytes) {
      v.fileCount = count;
      v.totalBytes = bytes;
      stampUpdated(v, actor, now);
      repos.versions.save(v);
    }
    return v;
  }

  /// Bytes the applications of a host store, without one application.
  protected long hostBytesWithout(TenantId t, AppHostId host, HtmlAppId except) {
    return repos.files.bytesByReference(t, "appHostId", host.value) - repos.files.bytesByReference(t, "appId",
      except.value);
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
abstract class ResourceInteractor(TEntity, TId, TInput) : HtmlRepositoryInteractor, IManageResource!(TEntity, TId, TInput) {
  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork, HtmlRepositoryPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract IHtmlRepositoryRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("host", "app", …; messages)
  protected abstract string term();
  /// "host" (audit entries)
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

  /// The scope that creates, changes and deletes (Manage, Deploy, Admin).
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

  /// What the audit entries tell about the entity: its name and application.
  protected Json auditData(const TEntity e) {
    auto j = Json.emptyObject;
    static if (is(typeof(e.name) : string))
      j["name"] = e.name;
    static if (is(typeof(e.appId) : const(HtmlAppId)))
      j["appId"] = e.appId.value;
    return j;
  }

  TEntity create(CreateCommand!TInput c) {
    auto id = idOrNew(c.id, "id");
    if (store.existsById(c.tenantId, TId(id)))
      throw HtmlRepositoryException.exists(term, id);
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
    emit(eventPrefix ~ ".created", c.tenantId, c.caller.user, id, auditData(e));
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
          throw HtmlRepositoryException.invalid("error.immutable", apiName(name), c.id);
        changed ~= name;
      }
    }
    fromInput(c.tenantId, e, after, false, c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    check(c.tenantId, e);
    beforeSave(c.tenantId, e, false, changed, c.caller);
    stampUpdated(e, c.caller.user, now);
    store.save(e);
    auto data = auditData(e);
    data["fields"] = changed.map!apiName.join(",");
    emit(eventPrefix ~ ".updated", c.tenantId, c.caller.user, c.id, data);
    return e;
  }

  TEntity get(TenantId t, TId id, const Caller caller) {
    auto e = store.findById(t, id);
    if (e.isNull || !visible(e, caller))
      throw HtmlRepositoryException.notFound(term, id.value);
    return e;
  }

  TEntity[] list(TenantId t, const Caller caller) {
    return store.findAll(t).filter!(e => visible(e, caller)).array;
  }

  void remove(TenantId t, TId id, const Caller caller) @trusted {
    auto e = get(t, id, caller);
    authorizeWrite(t, e, caller);
    Json data;
    batch(() {
      data = beforeRemove(t, e, caller);
      store.removeById(t, id);
    });
    foreach (string key, value; auditData(e))
      data[key] = value;
    emit(eventPrefix ~ ".deleted", t, caller.user, id.value, data);
  }
}

/// Unique names (case insensitive) of roles, app hosts, applications and routes.
void requireUniqueName(E)(E[] others, const E e, string term) {
  import std.uni : icmp;

  foreach (o; others)
    if (o.id != e.id && icmp(o.name, e.name) == 0)
      throw HtmlRepositoryException.conflict("rule.nameExists", "@term." ~ term, e.name);
}

///
unittest {
  assert(apiName("version_") == "version" && apiName("name") == "name");
  assert(cleanList([" a", "b ", "a", ""]) == ["a", "b"]);
  Role x, y;
  x.id = RoleId("x");
  x.name = "Auditor";
  y.id = RoleId("y");
  y.name = "auditor";
  assert(failsWith(HtmlRepositoryErrorKind.conflict, () { requireUniqueName([x], y, "role"); }));
  requireUniqueName([y], y, "role");
}
