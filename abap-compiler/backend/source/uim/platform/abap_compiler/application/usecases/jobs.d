/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Compilation jobs (IManageJobs): read (Read) and delete (Develop). Jobs
/// are created by the compiler and purged by the housekeeping after
/// jobRetentionDays.
module uim.platform.abap_compiler.application.usecases.jobs;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

class ManageJobsUseCase : AbapInteractor, IManageJobs {
  this(AbapRepositories repos, IClock clock, IAuditTrail audit, IAbapUnitOfWork unitOfWork, AbapPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  CompilationJob get(TenantId t, CompilationJobId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.jobs.findById(t, id), "job", id.value);
  }

  CompilationJob[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto jobs = repos.jobs.findAll(t);
    jobs.reverse();
    return jobs;
  }

  void remove(TenantId t, CompilationJobId id, const Caller caller) {
    caller.require(developScope);
    get(t, id, caller);
    repos.jobs.removeById(t, id);
    emit("job.deleted", t, caller.user, id.value);
  }
}
