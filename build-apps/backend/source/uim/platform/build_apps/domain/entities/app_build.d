/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A build of an application: the outcome of its check and, if it succeeded, the
/// bundle (a JSON document with the whole definition) as artifact.
module uim.platform.build_apps.domain.entities.app_build;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct AppBuild {
  mixin TenantEntity!AppBuildId;

  ApplicationId applicationId;
  string applicationName; /// at the time of the build
  string name;
  string description;
  BuildTarget buildTarget = BuildTarget.web;
  BuildStatus buildStatus = BuildStatus.failed;
  DeployStatus deployStatus = DeployStatus.notDeployed;
  string version_;
  string[] buildLog;
  Finding[] findings;
  string buildConfig; /// JSON object
  string artifact; /// the bundle (JSON text; "" for failed builds)
  string deployUrl;
  long startedAt;
  long finishedAt;
  long lastDeployAt;
  int errors;
  int warnings;

  bool succeeded() const {
    return buildStatus == BuildStatus.succeeded;
  }

  bool isDeployed() const {
    return deployStatus == DeployStatus.deployed;
  }

  long durationMicros() const {
    return finishedAt > startedAt ? (finishedAt - startedAt) / 10 : 0;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireVersion(version_);
    requireUrl(deployUrl, "deployUrl");
    requireJson(buildConfig, JsonKind.object, "buildConfig");
  }
}
