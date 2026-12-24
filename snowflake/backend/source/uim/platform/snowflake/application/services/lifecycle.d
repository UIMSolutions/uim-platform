/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Base of the resources with a state: updates may change the status along the
/// state machine (nextStates), operations switch it; both check the same
/// preconditions and trigger the same follow-up writes.
module uim.platform.snowflake.application.services.lifecycle;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

abstract class LifecycleInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  protected alias Status = typeof(TEntity.init.status);

  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// What lives in an account stays there.
  protected override string[] immutableAttributes() {
    return ["accountId"];
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    assignInput!(["status"])(e, i);
    static if (__traits(hasMember, TInput, "status"))
      if (!creating) {
        auto to = parseDomainEnumOr!Status(i.status, e.status, "status");
        if (to != e.status)
          enter(t, e, to);
      }
    static if (__traits(hasMember, TEntity, "accountId"))
      if (creating)
        accountOf(t, e.accountId.value);
  }

  /// Checks and times of a new state (default: none).
  protected void entering(TenantId t, ref TEntity e, Status to) {
  }

  /// Switch the state in memory: transition, preconditions, times.
  protected void enter(TenantId t, ref TEntity e, Status to) {
    if (!canTransition(cast(Status) e.status, to))
      throw SnowflakeException.ruleViolation("rule.statusTransition", "@term." ~ term, labelOf(e),
        "@status." ~ cast(string) e.status, "@status." ~ cast(string) to);
    entering(t, e, to);
    e.status = to;
  }

  /// The name in messages.
  protected string labelOf(const TEntity e) {
    static if (is(typeof(e.name) : string))
      return e.name;
    else
      return e.id.value;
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
