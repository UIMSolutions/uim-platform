/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The deployment history (IDeploymentHistory): read only, newest first.
module uim.platform.html_repository.application.usecases.deployments;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class DeploymentHistoryUseCase : HtmlRepositoryInteractor, IDeploymentHistory {
  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  Deployment[] list(TenantId t, const Caller caller, string appId = "") {
    caller.require(readScope);
    auto items = appId.length ? repos.deployments.findByReference(t, "appId", appId) : repos.deployments.findAll(t);
    items.reverse();
    return items;
  }

  Deployment get(TenantId t, DeploymentId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.deployments.findById(t, id), "deployment", id.value);
  }
}
