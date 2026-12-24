/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, drop and restore databases.
module uim.platform.snowflake.application.usecases.databases;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageDatabasesUseCase : LifecycleInteractor!(SnowflakeDatabase, SnowflakeDatabaseId, DatabaseInput), IManageDatabases {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(SnowflakeDatabase, SnowflakeDatabaseId) store() {
    return repos.databases;
  }

  protected override string term() {
    return "database";
  }

  protected override void entering(TenantId t, ref SnowflakeDatabase e, DatabaseStatus to) {
    if (e.isExpired(now))
      throw SnowflakeException.ruleViolation("rule.databaseExpired", e.name, e.retentionDays.to!string);
    e.droppedAt = to == DatabaseStatus.dropped ? now : 0;
  }

  protected override void beforeSave(TenantId t, ref SnowflakeDatabase e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.databases.findByReference(t, "accountId", e.accountId.value), e, "database");
  }

  SnowflakeDatabase drop(TenantId t, SnowflakeDatabaseId id, const Caller caller) {
    return switchTo(t, id, DatabaseStatus.dropped, "dropped", manageScope, caller);
  }

  SnowflakeDatabase restore(TenantId t, SnowflakeDatabaseId id, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    if (!e.isDropped)
      throw SnowflakeException.ruleViolation("rule.databaseNotDropped", e.name);
    return switchTo(t, id, DatabaseStatus.active, "restored", manageScope, caller);
  }
}
