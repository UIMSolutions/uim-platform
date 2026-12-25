/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Bases of the PostgreSQL resources: MaintainedInteractor maps the input by the
/// member names and keeps children in their instance; LifecycleInteractor adds
/// the state: updates may change the status along the state machine
/// (nextStates), operations switch it; both check the same preconditions.
module uim.platform.postgres.application.services.lifecycle;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

abstract class MaintainedInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// What belongs to an instance stays there.
  protected override string[] immutableAttributes() {
    return ["instanceId"];
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    assignInput!(["status"])(e, i);
    static if (__traits(hasMember, TEntity, "instanceId"))
      if (creating)
        instanceOf(t, e.instanceId.value);
  }

  /// The name in messages and audit entries: its own, else that of its instance.
  protected string labelOf(const TEntity e) {
    static if (is(typeof(e.name) : string))
      return e.name;
    else static if (__traits(hasMember, TEntity, "instanceId")) {
      auto i = repos.instances.findById(e.tenantId, e.instanceId);
      return i.isNull ? e.instanceId.value : i.name;
    } else
      return e.id.value;
  }

  protected override Json auditData(const TEntity e) {
    auto j = super.auditData(e);
    j["name"] = labelOf(e);
    return j;
  }

  /// At most one of its kind per instance.
  protected void requireSingle(TenantId t, const TEntity e) {
    static if (__traits(hasMember, TEntity, "instanceId"))
      if (store.findByReference(t, "instanceId", e.instanceId.value).any!(o => o.id != e.id))
        throw PostgresException.conflict("rule.onePerInstance", instanceOf(t, e.instanceId.value).name, "@term." ~ term);
  }
}

abstract class LifecycleInteractor(TEntity, TId, TInput) : MaintainedInteractor!(TEntity, TId, TInput) {
  protected alias Status = typeof(TEntity.init.status);

  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    if (!creating) {
      auto to = parseDomainEnumOr!Status(i.status, e.status, "status");
      if (to != e.status)
        enter(t, e, to);
    }
  }

  /// Checks and times of a new state (default: none).
  protected void entering(TenantId t, ref TEntity e, Status to) {
  }

  /// Switch the state in memory: transition, preconditions, times.
  protected void enter(TenantId t, ref TEntity e, Status to) {
    if (!canTransition(cast(Status) e.status, to))
      refuse(e, to);
    entering(t, e, to);
    e.status = to;
  }

  protected void refuse(const TEntity e, Status to) {
    throw PostgresException.ruleViolation("rule.statusTransition", "@term." ~ term, labelOf(e),
      "@status." ~ cast(string) e.status, "@status." ~ cast(string) to);
  }

  /// Save an operation: validation, audit fields, follow-ups, audit entry "<term>.<event>".
  protected TEntity saveOperation(TenantId t, TEntity e, Status from, string event, const Caller caller) @trusted {
    check(t, e);
    stampUpdated(e, caller.user, now);
    batch(() {
      store.save(e);
      afterUpdate(t, e, caller);
    });
    auto data = auditData(e);
    if (from != e.status) {
      data["from"] = cast(string) from;
      data["to"] = cast(string) e.status;
    }
    emit(eventPrefix ~ "." ~ event, t, caller.user, e.id.value, data);
    return e;
  }

  /// The plain operation: one state switch.
  protected TEntity switchTo(TenantId t, TId id, Status to, string event, string scope_, const Caller caller) {
    caller.require(scope_);
    auto e = get(t, id, caller);
    auto from = e.status;
    enter(t, e, to);
    return saveOperation(t, e, from, event, caller);
  }
}
