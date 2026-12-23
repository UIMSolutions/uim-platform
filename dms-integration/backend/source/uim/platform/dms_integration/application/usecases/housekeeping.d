/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): connected
/// repositories that are due are checked again, active documents past
/// their validity become obsolete, expired permissions are removed and
/// audit log entries beyond logRetentionDays are purged.
module uim.platform.dms_integration.application.usecases.housekeeping;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : DmsInteractor, IHousekeeping {
  protected ManageRepositoriesUseCase repositories;
  protected ManageDocumentsUseCase documents;
  protected ManagePermissionsUseCase permissions;

  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy,
    ManageRepositoriesUseCase repositories, ManageDocumentsUseCase documents, ManagePermissionsUseCase permissions) {
    super(repos, clock, audit, unitOfWork, policy);
    this.repositories = repositories;
    this.documents = documents;
    this.permissions = permissions;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    auto due = plusSeconds(at, -policy.repositoryCheckSeconds);
    batch(() {
      foreach (repository; repos.repositories.findAll(t)) {
        if (!isRemote(repository.repositoryType) || repository.status == RepositoryStatus.inactive
          || repository.lastCheckedAt > due)
          continue;
        r.checkedRepositories++;
        if (!repositories.recheck(t, repository, actor).ok)
          r.failedRepositories++;
      }
      foreach (d; repos.documents.findAll(t))
        if (documents.expire(t, d, actor))
          r.expiredDocuments++;
      r.expiredPermissions = permissions.removeExpired(t, actor);
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > r.checkedRepositories || r.failedRepositories > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
