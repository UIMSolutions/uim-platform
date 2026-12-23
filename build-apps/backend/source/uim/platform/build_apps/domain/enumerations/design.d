/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the design model: applications, pages, components, data, logic,
/// builds and project members.
module uim.platform.build_apps.domain.enumerations.design;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Where an application runs.
enum AppType : string {
  web = "web",
  mobile = "mobile",
  webAndMobile = "webAndMobile"
}

/// Lifecycle of an application.
enum AppStatus : string {
  draft = "draft", /// being designed
  active = "active", /// in use by the project
  published = "published", /// a build is deployed
  archived = "archived" /// read only
}

/// Outcome of the last build of an application; notBuilt if its content changed since.
enum BuildState : string {
  notBuilt = "notBuilt",
  succeeded = "succeeded",
  failed = "failed"
}

/// Purpose of a page (drives its initial layout).
enum PageType : string {
  blank = "blank",
  list = "list",
  detail = "detail",
  form = "form",
  dashboard = "dashboard",
  login = "login",
  settings = "settings",
  custom = "custom"
}

/// Palette group of a UI component.
enum ComponentCategory : string {
  basic = "basic",
  layout = "layout",
  input = "input",
  display = "display",
  navigation = "navigation",
  media = "media",
  chart = "chart",
  custom = "custom"
}

/// Maturity of a UI component.
enum ComponentStatus : string {
  active = "active",
  experimental = "experimental",
  deprecated_ = "deprecated"
}

/// Lifecycle of a data entity.
enum EntityStatus : string {
  draft = "draft",
  active = "active",
  deprecated_ = "deprecated"
}

/// Type of a field of a data entity.
enum FieldType : string {
  text = "text",
  number = "number",
  boolean = "boolean",
  date = "date",
  dateTime = "dateTime",
  object = "object",
  list = "list",
  image = "image",
  file = "file",
  reference = "reference"
}

/// Kind of system a data connection reaches.
enum ConnectionType : string {
  sapBtpDestination = "sapBtpDestination",
  odata = "odata",
  restApi = "restApi",
  sapS4Hana = "sapS4Hana",
  sapSuccessFactors = "sapSuccessFactors",
  sapAriba = "sapAriba",
  sapConcur = "sapConcur",
  graphql = "graphql",
  custom = "custom"
}

/// State of a data connection as maintained by the project.
enum ConnectionStatus : string {
  pending = "pending", /// not set up yet
  connected = "connected",
  disconnected = "disconnected",
  error = "error"
}

/// Authentication of a data connection.
enum AuthMethod : string {
  none = "none",
  basicAuth = "basicAuth",
  oauth2 = "oauth2",
  apiKey = "apiKey",
  sapBtpAuth = "sapBtpAuth",
  certificate = "certificate"
}

/// What starts a logic flow.
enum FlowTrigger : string {
  componentEvent = "componentEvent",
  pageMount = "pageMount",
  pageUnmount = "pageUnmount",
  appLaunch = "appLaunch",
  dataChange = "dataChange",
  timer = "timer",
  custom = "custom"
}

/// State of a logic flow.
enum FlowStatus : string {
  active = "active",
  inactive = "inactive",
  error = "error"
}

/// Platform a build is made for.
enum BuildTarget : string {
  web = "web",
  ios = "ios",
  android = "android",
  webAndMobile = "webAndMobile"
}

/// Outcome of a build.
enum BuildStatus : string {
  succeeded = "succeeded",
  failed = "failed"
}

/// Is the build the released one?
enum DeployStatus : string {
  notDeployed = "notDeployed",
  deployed = "deployed"
}

/// Role of a member in the project of one application.
enum ProjectRole : string {
  owner = "owner", /// everything, including members and deletion
  editor = "editor", /// design, build and deploy
  tester = "tester", /// build
  viewer = "viewer" /// read
}

/// State of a membership (only active members have rights).
enum MemberStatus : string {
  active = "active",
  invited = "invited",
  removed = "removed"
}

/// Severity of a finding of the application check.
enum FindingSeverity : string {
  error = "error",
  warning = "warning"
}

/// Can a build for the target be made of an application of the type?
bool supportsTarget(AppType type, BuildTarget target) pure {
  final switch (target) {
  case BuildTarget.web:
    return type != AppType.mobile;
  case BuildTarget.ios:
  case BuildTarget.android:
    return type != AppType.web;
  case BuildTarget.webAndMobile:
    return type == AppType.webAndMobile;
  }
}

///
unittest {
  assert(supportsTarget(AppType.web, BuildTarget.web) && !supportsTarget(AppType.web, BuildTarget.ios));
  assert(supportsTarget(AppType.webAndMobile, BuildTarget.android) && !supportsTarget(AppType.mobile, BuildTarget.webAndMobile));
}
