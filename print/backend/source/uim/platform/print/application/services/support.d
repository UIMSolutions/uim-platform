/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references and
/// the generic resource interactor (create / PATCH / get / list / delete with
/// validation, immutable attributes, visibility, authorization by the data
/// and audit entries).
module uim.platform.print.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.print;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct PrtPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  size_t maxDocumentBytes = 8 * 1024 * 1024; /// decoded size of a document content
  long documentRetentionDays = 30; /// default expiry of new documents (0 = never)
  long clientTimeoutSeconds = 300; /// a print client without heartbeat becomes inactive
  size_t maxFetchTasks = 20; /// tasks a print client gets per fetch
  long logRetentionDays = 30; /// audit log entries are purged afterwards
}

/// API name of an input member ("scope_" → "scope": D keywords).
string apiName(string member) pure {
  return member.length > 1 && member[$ - 1] == '_' ? member[0 .. $ - 1] : member;
}

/// Actor of the worker and of the start-up.
enum string systemActor = "system";

/// Return the entity or throw notFound (term: catalog term key).
T required(T)(T entity, string term, lazy string id) {
  if (entity.isNull)
    throw PrtException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw PrtException.invalid("error.required", "@field.tenant");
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

/// Base class of all interactors: repositories, clock, audit trail, unit of work and policy.
abstract class PrtInteractor {
  protected PrtRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IPrtUnitOfWork unitOfWork;
  protected PrtPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediatePrtUnitOfWork;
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
  protected PrintQueue queueOf(TenantId t, string id) {
    auto q = id.strip;
    if (q.length == 0)
      throw PrtException.invalid("error.required", "@field.queueId");
    return required(repos.queues.findById(t, PrintQueueId(q)), "queue", q);
  }

  protected Printer printerOf(TenantId t, string id) {
    return required(repos.printers.findById(t, PrinterId(id.strip)), "printer", id.strip);
  }

  protected PrintDocument documentOf(TenantId t, string id) {
    auto d = id.strip;
    if (d.length == 0)
      throw PrtException.invalid("error.required", "@field.documentId");
    return required(repos.documents.findById(t, PrintDocumentId(d)), "document", d);
  }

  /// The default queue of the tenant (isNull if there is none).
  protected PrintQueue defaultQueueOf(TenantId t) {
    foreach (q; repos.queues.findAll(t))
      if (q.isDefault)
        return q;
    return PrintQueue.init;
  }

  /// Open (pending, fetched, processing) tasks referencing a queue or document.
  protected size_t openTasks(TenantId t, string attribute, string value) {
    return repos.tasks.findByReference(t, attribute, value).count!(x => x.isOpen);
  }
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (owner, status).
abstract class ResourceInteractor(TEntity, TId, TInput) : PrtInteractor, IManageResource!(TEntity, TId, TInput) {
  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract IPrtRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("queue", "task", …; messages)
  protected abstract string term();
  /// "queue" (audit entries)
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

  /// May the caller create, change or delete the entity? Throws forbidden /
  /// ruleViolation (default: nothing to check beyond the entity set scope).
  protected void authorizeWrite(TenantId t, const TEntity e, const Caller caller) {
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
      throw PrtException.exists(term, id);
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
          throw PrtException.invalid("error.immutable", apiName(name), c.id);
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
      throw PrtException.notFound(term, id.value);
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

///
unittest {
  assert(apiName("scope_") == "scope" && apiName("name") == "name");
}
