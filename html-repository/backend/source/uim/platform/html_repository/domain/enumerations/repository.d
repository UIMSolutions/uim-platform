/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the repository model: app hosts (service instances), HTML5
/// applications, their versions, routes and deployments.
module uim.platform.html_repository.domain.enumerations.repository;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Service plan of an app host service instance.
enum AppHostPlan : string {
  appHost = "app-host", /// owns applications and stores their static content
  appRuntime = "app-runtime" /// read-only consumer (an application router reads content)
}

/// An app host is usable unless an operator suspended it (content is not served).
enum AppHostStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Who may read the content of an application.
enum AppVisibility : string {
  private_ = "private", /// the tenant's users (scope Read)
  public_ = "public" /// everyone who knows the URL
}

/// Lifecycle of an application (derived from its deployments).
enum AppStatus : string {
  draft = "draft", /// never deployed
  deployed = "deployed", /// an active version serves the content
  undeployed = "undeployed" /// was deployed, has no active version now
}

/// Lifecycle of an application version. Only drafts can change their files;
/// one version per application is active.
enum VersionStatus : string {
  draft = "draft",
  active = "active",
  deprecated_ = "deprecated",
  archived = "archived"
}

enum DeploymentOperation : string {
  deploy = "deploy", /// a draft (or a newer version) became active
  rollback = "rollback", /// a deprecated version became active again
  undeploy = "undeploy" /// the active version was taken down
}

enum DeploymentStatus : string {
  succeeded = "succeeded",
  failed = "failed"
}

/// Authentication of a route (mirrors the authenticationType of xs-app.json).
enum RouteAuthentication : string {
  none = "none", /// anonymous access
  xsuaa = "xsuaa", /// a token of the tenant (scope Read)
  basic = "basic" /// a token of the tenant (scope Read); kept for xs-app.json parity
}

/// May a version go from one state to the other?
///
///   draft       → active | archived
///   active      → deprecated            (another version is deployed, or undeploy)
///   deprecated  → active | archived     (rollback, clean-up)
///   archived    → –                     (final; housekeeping removes it)
bool canTransition(VersionStatus from, VersionStatus to) pure {
  if (from == to)
    return false;
  final switch (from) {
  case VersionStatus.draft:
    return to == VersionStatus.active || to == VersionStatus.archived;
  case VersionStatus.active:
    return to == VersionStatus.deprecated_;
  case VersionStatus.deprecated_:
    return to == VersionStatus.active || to == VersionStatus.archived;
  case VersionStatus.archived:
    return false;
  }
}

/// Files of a version can be added, replaced and removed only while it is a draft
/// (released versions are immutable: caches and rollbacks stay valid).
bool isEditable(VersionStatus s) pure {
  return s == VersionStatus.draft;
}

///
unittest {
  assert(canTransition(VersionStatus.draft, VersionStatus.active));
  assert(canTransition(VersionStatus.active, VersionStatus.deprecated_));
  assert(!canTransition(VersionStatus.active, VersionStatus.draft), "released versions stay released");
  assert(canTransition(VersionStatus.deprecated_, VersionStatus.active), "rollback");
  assert(!canTransition(VersionStatus.archived, VersionStatus.active) && !canTransition(VersionStatus.draft, VersionStatus.draft));
  assert(isEditable(VersionStatus.draft) && !isEditable(VersionStatus.deprecated_));
  assert(parseDomainEnum!AppHostPlan("app_host", "plan") == AppHostPlan.appHost);
  assert(parseDomainEnum!AppVisibility("PUBLIC", "visibility") == AppVisibility.public_);
}
