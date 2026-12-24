/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An HTML5 application of an app host. Its name is unique in the tenant and
/// part of the content URL (/content/<name>/…); the active version serves the
/// content. Public applications can be read without authentication.
module uim.platform.html_repository.domain.entities.html_app;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct HtmlApp {
  mixin TenantEntity!HtmlAppId;

  AppHostId appHostId;
  string name; /// application name (URL segment)
  string title; /// display title
  string description;
  string cloudService; /// sap.cloud.service of the manifest ("uim.orders"), optional
  AppVisibility visibility = AppVisibility.private_;
  string[] labels;
  // state (maintained by deployments)
  AppStatus status = AppStatus.draft;
  AppVersionId activeVersionId;
  string activeVersionCode;
  long deployedAt;

  bool isDeployed() const {
    return status == AppStatus.deployed && !activeVersionId.isNull;
  }

  bool isPublic() const {
    return visibility == AppVisibility.public_;
  }

  void validate() const {
    requireId(appHostId.value, "appHostId");
    requireAppName(name);
    requireMaxLength(title, maxNameLength, "title");
    requireMaxLength(description, maxDescriptionLength, "description");
    requireCloudService(cloudService);
    foreach (l; labels)
      requireMaxLength(l, 100, "labels");
  }
}

///
unittest {
  HtmlApp a;
  a.appHostId = AppHostId("prod");
  a.name = "orders";
  a.validate();
  assert(!a.isDeployed && !a.isPublic);
  a.status = AppStatus.deployed;
  a.activeVersionId = AppVersionId("v1");
  assert(a.isDeployed);
  a.name = "my orders";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { a.validate(); }));
}
