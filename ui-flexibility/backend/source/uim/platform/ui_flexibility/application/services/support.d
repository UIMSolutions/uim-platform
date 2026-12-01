/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references, the
/// draft of the CUSTOMER layer and the generic resource interactor (create /
/// PATCH / get / list / delete with validation, immutable attributes,
/// visibility, layer authorization and audit entries).
module uim.platform.ui_flexibility.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct FlxPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  size_t maxContentBytes = defaultMaxContentBytes; /// JSON content of changes, variants, personalizations
  size_t maxChangesPerApplication = 5000;
  size_t keepInactiveVersions = 20; /// older inactive versions are removed on activation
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
    throw FlxException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw FlxException.invalid("error.required", "@field.tenant");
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
abstract class FlxInteractor {
  protected FlxRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IFlxUnitOfWork unitOfWork;
  protected FlxPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateFlxUnitOfWork;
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
  protected FlexApplication applicationOf(TenantId t, string id) {
    auto a = id.strip;
    if (a.length == 0)
      throw FlxException.invalid("error.required", "@field.applicationId");
    return required(repos.applications.findById(t, FlexApplicationId(a)), "application", a);
  }

  /// The application must accept new content of the layer.
  protected void requireAccepts(const FlexApplication app, FlexLayer layer) {
    if (app.status != FlexApplicationStatus.active)
      throw FlxException.ruleViolation("rule.applicationInactive", app.id.value);
    if (layer == FlexLayer.customer && !app.adaptationEnabled)
      throw FlxException.ruleViolation("rule.adaptationDisabled", app.id.value);
    if (layer == FlexLayer.user && !app.personalizationEnabled)
      throw FlxException.ruleViolation("rule.personalizationDisabled", app.id.value);
  }

  // ── versions of the CUSTOMER layer ─────────────────────────────────────
  protected FlexVersion versionIn(TenantId t, FlexApplicationId app, FlexVersionStatus status) {
    foreach (v; repos.versions.findByReference(t, "applicationId", app.value))
      if (v.status == status)
        return v;
    return FlexVersion.init;
  }

  protected FlexVersion draftVersion(TenantId t, FlexApplicationId app) {
    return versionIn(t, app, FlexVersionStatus.draft);
  }

  protected FlexVersion activeVersion(TenantId t, FlexApplicationId app) {
    return versionIn(t, app, FlexVersionStatus.active);
  }

  /// The draft of the application; a new draft starts as a copy of the
  /// CUSTOMER layer content of the active version.
  protected FlexVersion ensureDraft(TenantId t, FlexApplicationId app, UserId actor, string title = "",
    string description = "") {
    auto existing = draftVersion(t, app);
    if (!existing.isNull)
      return existing;
    auto active = activeVersion(t, app);
    FlexVersion d;
    batch(() {
      stampCreated!(FlexVersion, FlexVersionId)(d, t, actor, newResourceId(), nextTime);
      d.applicationId = app;
      d.title = title.strip;
      d.description = description.strip;
      d.status = FlexVersionStatus.draft;
      d.basedOnVersionId = active.id;
      d.validate();
      repos.versions.save(d);
      if (!active.isNull)
        copyContent(t, active.id, d.id, actor);
    });
    emit("draft.created", t, actor, d.id.value, Json([
        "applicationId": Json(app.value), "basedOn": Json(active.id.value)
      ]));
    return d;
  }

  /// Copy the CUSTOMER layer changes and variants of a version into another.
  protected void copyContent(TenantId t, FlexVersionId from, FlexVersionId to, UserId actor) {
    foreach (c; repos.changes.findByReference(t, "versionId", from.value)) {
      auto copy = c;
      copy.id = FlexChangeId(newResourceId());
      copy.versionId = to;
      copy.updatedAt = now;
      copy.updatedBy = actor;
      repos.changes.save(copy);
    }
    foreach (v; repos.variants.findByReference(t, "versionId", from.value)) {
      auto copy = v;
      copy.id = FlexVariantId(newResourceId());
      copy.versionId = to;
      copy.updatedAt = now;
      copy.updatedBy = actor;
      repos.variants.save(copy);
    }
  }

  /// Remove a version with its content; returns what was removed.
  protected DiscardResult removeVersion(TenantId t, const FlexVersion v) {
    DiscardResult r;
    r.versionId = v.id.value;
    batch(() {
      r.changes = repos.changes.removeByReference(t, "versionId", v.id.value);
      r.variants = repos.variants.removeByReference(t, "versionId", v.id.value);
      repos.versions.removeById(t, v.id);
    });
    return r;
  }

  /// CUSTOMER layer content can only change in the draft.
  protected void requireDraft(TenantId t, FlexVersionId id) {
    auto v = repos.versions.findById(t, id);
    if (v.isNull || !v.isDraft)
      throw FlxException.ruleViolation("rule.versionNotDraft", id.value);
  }

  /// The owner of USER layer content: the requested user (others need
  /// Admin) or the caller.
  protected string ownerFor(string requested, const Caller caller) {
    auto u = requested.strip;
    if (u.length == 0)
      return caller.user.value;
    if (u != caller.user.value && !caller.has(adminScope))
      throw FlxException.forbidden("error.otherUser");
    return u;
  }
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (layer, owner).
abstract class ResourceInteractor(TEntity, TId, TInput) : FlxInteractor, IManageResource!(TEntity, TId, TInput) {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract IFlxRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("application", "change", …; messages)
  protected abstract string term();
  /// "application" (audit entries)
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
      throw FlxException.exists(term, id);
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
          throw FlxException.invalid("error.immutable", apiName(name), c.id);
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
      throw FlxException.notFound(term, id.value);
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
