/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An application of the no-code platform: its settings, the state of its last
/// build and its languages. Pages, data entities, connections, flows, builds
/// and members reference it and are deleted with it.
module uim.platform.build_apps.domain.entities.application;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct Application {
  mixin TenantEntity!ApplicationId;

  string name;
  string description;
  AppType appType = AppType.web;
  AppStatus status = AppStatus.draft;
  string version_ = "1.0.0";
  string iconUrl;
  string themeConfig; /// JSON object
  string globalVariables; /// JSON object
  string defaultLanguage = "en";
  string[] supportedLanguages = ["en"];
  UserId owner;
  // state of the last build (computed)
  BuildState buildState = BuildState.notBuilt;
  AppBuildId lastBuildId;
  long lastBuildAt;
  int errors; /// findings of the last build
  int warnings;
  int builds; /// builds so far

  bool isArchived() const {
    return status == AppStatus.archived;
  }

  /// Remember the outcome of a build.
  void recordBuild(const AppBuild b) {
    buildState = b.buildStatus == BuildStatus.succeeded ? BuildState.succeeded : BuildState.failed;
    lastBuildId = b.id;
    lastBuildAt = b.startedAt;
    errors = b.errors;
    warnings = b.warnings;
    builds++;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireVersion(version_);
    requireUrl(iconUrl, "iconUrl", true);
    requireLanguageTag(defaultLanguage);
    foreach (l; supportedLanguages)
      requireLanguageTag(l);
    if (!supportedLanguages.canFind(defaultLanguage))
      throw BuildAppsException.invalid("error.defaultLanguage", defaultLanguage);
    requireJson(themeConfig, JsonKind.object, "themeConfig");
    requireJson(globalVariables, JsonKind.object, "globalVariables");
  }
}

///
unittest {
  Application a;
  a.id = ApplicationId("fs");
  a.name = "Field Service";
  a.validate();
  a.defaultLanguage = "de";
  assert(failsWith(BuildAppsErrorKind.invalid, () { a.validate(); }), "the default language must be supported");
  a.supportedLanguages ~= "de";
  a.themeConfig = `{"primaryColor":"#0a6ed1"}`;
  a.validate();
  a.version_ = "one";
  assert(failsWith(BuildAppsErrorKind.invalid, () { a.validate(); }));
}
