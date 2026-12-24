/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The record of a deployment operation of an application (deploy, rollback,
/// undeploy): which version became active, which one it replaced, how many
/// files and bytes went live, and whether it succeeded. Written by the
/// deployment use case only; the deployment history of the UI.
module uim.platform.html_repository.domain.entities.deployment;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct Deployment {
  mixin TenantEntity!DeploymentId;

  HtmlAppId appId;
  string appName;
  AppVersionId versionId;
  string versionCode;
  AppVersionId previousVersionId;
  string previousVersionCode;
  DeploymentOperation operation = DeploymentOperation.deploy;
  DeploymentStatus status = DeploymentStatus.succeeded;
  long fileCount;
  long totalBytes;
  string message;

  bool succeeded() const {
    return status == DeploymentStatus.succeeded;
  }

  void validate() const {
    requireId(appId.value, "appId");
    requireMaxLength(message, 2000, "message");
  }
}

///
unittest {
  Deployment d;
  d.appId = HtmlAppId("orders");
  d.validate();
  assert(d.succeeded);
  d.status = DeploymentStatus.failed;
  assert(!d.succeeded);
}
