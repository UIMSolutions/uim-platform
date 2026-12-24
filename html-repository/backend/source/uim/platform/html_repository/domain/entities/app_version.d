/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A version of an application: a set of static files under a semantic
/// version code. Drafts collect files; deploying makes a version active (the
/// previous active one becomes deprecated). Released versions are immutable.
module uim.platform.html_repository.domain.entities.app_version;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Default entry point of a version (served for "/" and folder requests).
enum string defaultEntryPoint = "index.html";

struct AppVersion {
  mixin TenantEntity!AppVersionId;

  HtmlAppId appId;
  AppHostId appHostId; /// the host of the application (quota)
  string versionCode;
  string description;
  string entryPoint = defaultEntryPoint;
  VersionStatus status = VersionStatus.draft;
  // facts of the files (maintained by uploads)
  long fileCount;
  long totalBytes;
  long activatedAt;
  long statusChangedAt;

  bool isEditable() const {
    return .isEditable(status);
  }

  bool isActive() const {
    return status == VersionStatus.active;
  }

  void validate() const {
    requireId(appId.value, "appId");
    requireVersionCode(versionCode);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireFilePath(entryPoint, "entryPoint");
    requireRange(fileCount, 0, 1_000_000, "fileCount");
  }
}

///
unittest {
  AppVersion v;
  v.appId = HtmlAppId("orders");
  v.versionCode = "1.0.0";
  v.validate();
  assert(v.isEditable && !v.isActive);
  v.status = VersionStatus.active;
  assert(!v.isEditable && v.isActive);
  v.entryPoint = "../index.html";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { v.validate(); }));
}
