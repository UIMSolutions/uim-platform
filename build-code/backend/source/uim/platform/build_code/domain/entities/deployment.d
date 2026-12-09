/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A deployment of a built project version to a platform and landscape.
/// At most one deployment per project, platform and landscape is active; a
/// newer one supersedes it, a rollback re-activates the previous one.
/// Production deployments are requested (pending) and approved or rejected
/// by someone else with the Release scope.
module uim.platform.build_code.domain.entities.deployment;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct Deployment {
  mixin TenantEntity!DeploymentId;

  ProjectId projectId;
  BuildJobId jobId; /// the build that produced it ("" = manual upload)
  Platform platform = Platform.cloudFoundry;
  Landscape landscape = Landscape.development;
  string version_;
  DeploymentStatus status = DeploymentStatus.pending;
  string url; /// of the deployed application
  string note; /// of the requester or the decision
  string decidedBy;
  long decidedAt;
  long activatedAt;

  bool isActive() const {
    return status == DeploymentStatus.active;
  }

  bool isPending() const {
    return status == DeploymentStatus.pending;
  }

  /// "<project>|<platform>|<landscape>": one active deployment per target.
  string target() const {
    return targetKey(projectId, platform, landscape);
  }

  void validate() const {
    requireId(id.value, "deploymentId");
    requireId(projectId.value, "projectId");
    requireOptionalId(jobId.value, "jobId");
    requireSemVer(version_);
    requireMaxLength(note, 2000, "note");
    requireMaxLength(url, 512, "url");
  }
}

string targetKey(ProjectId project, Platform platform, Landscape landscape) {
  return project.value ~ "|" ~ cast(string) platform ~ "|" ~ cast(string) landscape;
}

///
unittest {
  Deployment d;
  d.id = DeploymentId("d1");
  d.projectId = ProjectId("bookshop");
  assert(failsWith(BcdErrorKind.invalid, () { d.validate(); }), "version required");
  d.version_ = "1.2.0";
  d.validate();
  assert(d.isPending && d.target == "bookshop|cloud-foundry|development");
}
