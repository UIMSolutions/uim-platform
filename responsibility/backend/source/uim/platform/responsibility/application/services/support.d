/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references, the
/// launching of job runs and the generic resource interactor (create /
/// PATCH / get / list / delete with validation, immutable attributes,
/// visibility, authorization by the data and audit entries).
module uim.platform.responsibility.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct RspPolicy {
  int maxFailedLogins = 5; /// failed logins before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock
  size_t minPasswordLength = 10;
  size_t maxNotebookBytes = 1024 * 1024; /// source of a notebook
  long runRetentionDays = 30; /// finished job runs are purged afterwards
  long logRetentionDays = 30; /// audit log entries are purged afterwards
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
    throw RspException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw RspException.invalid("error.required", "@field.tenant");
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

/// Trimmed, de-duplicated, non-empty list entries (tags, columns).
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
abstract class RspInteractor {
  protected RspRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IRspUnitOfWork unitOfWork;
  protected RspPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateRspUnitOfWork;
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
  protected Workspace workspaceOf(TenantId t, string id) {
    auto w = id.strip;
    if (w.length == 0)
      throw RspException.invalid("error.required", "@field.workspaceId");
    return required(repos.workspaces.findById(t, WorkspaceId(w)), "workspace", w);
  }

  /// A referenced object must live in the same workspace.
  protected static void requireSameWorkspace(string term, string id, WorkspaceId actual, WorkspaceId expected) {
    if (actual != expected)
      throw RspException.ruleViolation("rule.otherWorkspace", "@term." ~ term, id);
  }

  protected Cluster clusterOf(TenantId t, string id, WorkspaceId workspace) {
    auto c = required(repos.clusters.findById(t, ClusterId(id.strip)), "cluster", id.strip);
    requireSameWorkspace("cluster", c.id.value, c.workspaceId, workspace);
    return c;
  }

  protected SqlWarehouse warehouseOf(TenantId t, string id, WorkspaceId workspace) {
    auto w = required(repos.warehouses.findById(t, SqlWarehouseId(id.strip)), "warehouse", id.strip);
    requireSameWorkspace("warehouse", w.id.value, w.workspaceId, workspace);
    return w;
  }

  protected Job jobOf(TenantId t, JobId id) {
    return required(repos.jobs.findById(t, id), "job", id.value);
  }

  /// Runs of a job that are queued or running.
  protected JobRun[] activeRuns(TenantId t, JobId job) {
    return repos.runs.findByReference(t, "jobId", job.value).filter!(r => r.isActive).array;
  }

  // ── job runs ─────────────────────────────────────────────────────────────
  /// Create a run of the job: the workspace must run, the job must be
  /// active; a terminated cluster (or a stopped SQL warehouse) is started.
  /// The run starts at once or waits (queued) while maxConcurrentRuns runs
  /// are running.
  protected JobRun launch(TenantId t, Job job, RunTrigger trigger, int attempt, string retryOf, string parameters,
    UserId actor) {
    if (job.status == JobStatus.paused)
      throw RspException.ruleViolation("rule.jobPaused", job.id.value);
    requireRunning(workspaceOf(t, job.workspaceId.value));
    auto params = parameters.strip.length ? parameters.strip : job.parameters;
    requireOptionalJsonObject(params, "parameters");
    auto at = nextTime;
    JobRun r;
    batch(() {
      string clusterRef = job.taskType == JobTaskType.sql ? "" : "job-cluster";
      if (!job.clusterId.isNull && job.taskType != JobTaskType.sql) {
        auto c = clusterOf(t, job.clusterId.value, job.workspaceId);
        if (c.state == ClusterState.error_ || c.state == ClusterState.terminating)
          throw RspException.ruleViolation("rule.clusterUnavailable", c.id.value, cast(string) c.state);
        if (c.state == ClusterState.terminated) {
          startCluster(c, at);
          emit("cluster.started", t, actor, c.id.value, Json(["reason": Json("job " ~ job.id.value)]));
        }
        c.lastActivityAt = at;
        repos.clusters.save(c);
        clusterRef = c.id.value;
      }
      string warehouseRef;
      if (!job.warehouseId.isNull) {
        auto w = warehouseOf(t, job.warehouseId.value, job.workspaceId);
        if (w.state == WarehouseState.stopped) {
          startWarehouse(w, at);
          emit("warehouse.started", t, actor, w.id.value, Json(["reason": Json("job " ~ job.id.value)]));
        }
        w.lastActivityAt = at;
        repos.warehouses.save(w);
        warehouseRef = w.id.value;
      }
      auto existing = repos.runs.findByReference(t, "jobId", job.id.value);
      int number;
      foreach (x; existing)
        number = max(number, x.runNumber);
      auto running = existing.count!(x => x.state == RunState.running);

      stampCreated!(JobRun, JobRunId)(r, t, actor, newResourceId(), at);
      r.jobId = job.id;
      r.workspaceId = job.workspaceId;
      r.runNumber = number + 1;
      r.trigger = trigger;
      r.attempt = attempt;
      r.retryOf = retryOf;
      r.clusterId = clusterRef;
      r.warehouseId = warehouseRef;
      r.parameters = params;
      if (running < job.maxConcurrentRuns)
        transition(r, RunState.running, at);
      r.validate();
      repos.runs.save(r);
    });
    emit(r.state == RunState.running ? "run.started" : "run.queued", t, actor, r.id.value, Json([
        "job": Json(job.id.value), "trigger": Json(cast(string) trigger), "attempt": Json(attempt)
      ]));
    return r;
  }

  /// Start the oldest queued runs of a job while slots are free.
  protected void startQueued(TenantId t, JobId jobId, UserId actor) {
    auto job = repos.jobs.findById(t, jobId);
    if (job.isNull)
      return;
    auto runs = repos.runs.findByReference(t, "jobId", jobId.value);
    auto running = runs.count!(x => x.state == RunState.running);
    foreach (r; runs) {
      if (running >= job.maxConcurrentRuns)
        break;
      if (r.state != RunState.queued)
        continue;
      transition(r, RunState.running, now);
      stampUpdated(r, actor, now);
      repos.runs.save(r);
      running++;
      emit("run.started", t, actor, r.id.value, Json(["job": Json(jobId.value), "reason": Json("slot free")]));
    }
  }
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (owner, state).
abstract class ResourceInteractor(TEntity, TId, TInput) : RspInteractor, IManageResource!(TEntity, TId, TInput) {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract IRspRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("cluster", "job", …; messages)
  protected abstract string term();
  /// "cluster" (audit entries)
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
      throw RspException.exists(term, id);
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
          throw RspException.invalid("error.immutable", apiName(name), c.id);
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
      throw RspException.notFound(term, id.value);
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

/// A resource of a workspace (workspaceId cannot change).
abstract class WorkspaceResourceInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string[] immutableAttributes() {
    return ["workspaceId"];
  }

  /// Another entity of the workspace with the same value (names, paths).
  protected bool taken(TenantId t, const TEntity e, scope bool delegate(const TEntity) @safe same) {
    foreach (other; store.findByReference(t, "workspaceId", e.workspaceId.value))
      if (other.id != e.id && same(other))
        return true;
    return false;
  }
}

/// A resource owned by its creator: Develop creates; the owner changes and
/// deletes with Develop, everybody else needs Manage.
abstract class OwnedResourceInteractor(TEntity, TId, TInput) : WorkspaceResourceInteractor!(TEntity, TId, TInput) {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override void authorizeWrite(TenantId t, const TEntity e, const Caller caller) {
    caller.requireOwnerOr(e.createdBy, developScope, manageScope);
  }
}

///
unittest {
  assert(apiName("version_") == "version" && apiName("name") == "name");
  assert(cleanList([" a", "b ", "a", ""]) == ["a", "b"]);
}
