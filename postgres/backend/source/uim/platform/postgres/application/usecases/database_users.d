/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, lock and unlock the users inside the instances.
module uim.platform.postgres.application.usecases.database_users;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageDatabaseUsersUseCase : LifecycleInteractor!(DatabaseUser, DatabaseUserId, DatabaseUserInput), IManageDatabaseUsers {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(DatabaseUser, DatabaseUserId) store() {
    return repos.databaseUsers;
  }

  protected override string term() {
    return "databaseUser";
  }

  protected override string labelOf(const DatabaseUser e) {
    return e.username;
  }

  protected override void fromInput(TenantId t, ref DatabaseUser e, DatabaseUserInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    e.roles = normalizeValues!DatabaseRole(e.roles, "roles");
  }

  protected override void beforeSave(TenantId t, ref DatabaseUser e, bool creating, const string[] changed,
    const Caller caller) {
    if (repos.databaseUsers.findByReference(t, "instanceId", e.instanceId.value)
      .any!(u => u.id != e.id && sameName(u.username, e.username)))
      throw PostgresException.conflict("rule.nameExists", "@term.databaseUser", e.username);
  }

  DatabaseUser lock(TenantId t, DatabaseUserId id, const Caller caller) {
    return switchTo(t, id, DatabaseUserStatus.locked, "locked", operateScope, caller);
  }

  DatabaseUser unlock(TenantId t, DatabaseUserId id, const Caller caller) {
    return switchTo(t, id, DatabaseUserStatus.active, "unlocked", operateScope, caller);
  }
}
