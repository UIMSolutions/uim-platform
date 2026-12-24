/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): versions archived
/// more than versionRetentionDays ago (with their files), deployment records
/// beyond deploymentRetentionDays and audit log entries beyond
/// logRetentionDays are purged.
module uim.platform.html_repository.application.usecases.housekeeping;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : HtmlRepositoryInteractor, IHousekeeping {
  protected IFileContentStore contents;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IFileContentStore contents) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "HousekeepingUseCase needs a file content store");
    this.contents = contents;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    string[] removedFiles;
    batch(() {
      auto cutoff = plusDays(at, -policy.versionRetentionDays);
      foreach (v; repos.versions.findAll(t))
        if (v.status == VersionStatus.archived && v.statusChangedAt < cutoff) {
          foreach (f; repos.files.findByReference(t, "versionId", v.id.value))
            removedFiles ~= f.id.value;
          r.files += repos.files.removeByReference(t, "versionId", v.id.value);
          if (repos.versions.removeById(t, v.id))
            r.versions++;
        }
      r.deployments = repos.deployments.removeBefore(t, plusDays(at, -policy.deploymentRetentionDays));
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    foreach (id; removedFiles)
      contents.remove(t, id);
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
