/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: app hosts of both plans (one
/// suspended), applications in every interesting state — deployed with a
/// deprecated predecessor and a draft successor, public, undeployed (its
/// route is broken), a failed deployment — and the routes of an application
/// router.
module uim.platform.html_repository.application.services.demo_data;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// The static files of a small UI5 demo application.
string[string] demoFiles(string name, string title, string versionCode) {
  string[string] files;
  files["index.html"] = "<!DOCTYPE html>\n<html lang=\"en\">\n<head>\n  <meta charset=\"utf-8\">\n  <title>" ~ title
    ~ "</title>\n  <link rel=\"stylesheet\" href=\"css/style.css\">\n  <script id=\"sap-ui-bootstrap\" "
    ~ "src=\"https://sdk.openui5.org/resources/sap-ui-core.js\" data-sap-ui-async=\"true\" "
    ~ "data-sap-ui-resource-roots='{\"uim." ~ name.replace("-", "") ~ "\": \"./\"}' "
    ~ "data-sap-ui-on-init=\"module:sap/ui/core/ComponentSupport\"></script>\n</head>\n<body class=\"sapUiBody\">\n"
    ~ "  <div data-sap-ui-component data-name=\"uim." ~ name.replace("-", "") ~ "\"></div>\n</body>\n</html>\n";
  files["Component.js"] = "sap.ui.define([\"sap/ui/core/UIComponent\"], function (UIComponent) {\n  \"use strict\";\n"
    ~ "  return UIComponent.extend(\"uim." ~ name.replace("-", "") ~ ".Component\", {\n"
    ~ "    metadata: { manifest: \"json\" }\n  });\n});\n";
  files["manifest.json"] = "{\n  \"_version\": \"1.60.0\",\n  \"sap.app\": {\n    \"id\": \"uim." ~ name.replace("-", "")
    ~ "\",\n    \"title\": \"" ~ title ~ "\",\n    \"applicationVersion\": { \"version\": \"" ~ versionCode
    ~ "\" }\n  },\n  \"sap.cloud\": { \"public\": true, \"service\": \"uim." ~ name.replace("-", "") ~ "\" }\n}\n";
  files["css/style.css"] = ".appTitle { font-weight: 600; }\n";
  files["i18n/i18n.properties"] = "appTitle=" ~ title ~ "\n";
  files["i18n/i18n_de.properties"] = "appTitle=" ~ title ~ " (DE)\n";
  return files;
}

SeedResult seedDemoData(HtmlRepositoryPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.hosts.list(t, system).length > 0)
    throw HtmlRepositoryException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto operator = Caller.system("olivia.ops");
  auto developer = Caller.system("dev.ui");

  void host(string id, string name, string plan, long sizeLimitMb, string description, string[] labels) {
    AppHostInput i;
    i.name = name;
    i.plan = plan;
    i.sizeLimitMb = sizeLimitMb;
    i.description = description;
    i.subaccountId = "sa-" ~ t.value;
    i.labels = labels;
    ports.hosts.create(createCommand(t, operator, id, i));
    r.hosts++;
  }

  void app(string id, string hostId, string title, string visibility, string description, string[] labels) {
    AppInput i;
    i.appHostId = hostId;
    i.name = id;
    i.title = title;
    i.visibility = visibility;
    i.description = description;
    i.cloudService = "uim." ~ id.replace("-", "");
    i.labels = labels;
    ports.apps.create(createCommand(t, developer, id, i));
    r.apps++;
  }

  /// A version with the demo files (skip: paths left out, e.g. the entry point).
  string version_(string appId, string code, string title, string description, string[] skip = null) {
    VersionInput i;
    i.appId = appId;
    i.versionCode = code;
    i.description = description;
    auto id = appId ~ "-" ~ code.replace(".", "-").replace("+", "-");
    ports.versions.create(createCommand(t, developer, id, i));
    r.versions++;
    foreach (path, text; demoFiles(appId, title, code)) {
      if (skip.canFind(path))
        continue;
      UploadFileRequest u;
      u.tenantId = t;
      u.caller = developer;
      u.versionId = id;
      u.path = path;
      u.content = cast(const(ubyte)[]) text;
      ports.files.upload(u);
      r.files++;
    }
    return id;
  }

  void deploy(string appId, string versionId, string message) {
    ports.apps.deploy(DeployRequest(t, developer, appId, versionId, message));
    r.deployments++;
  }

  void route(string name, string source, string appId, string authentication, string cacheControl, string description) {
    RouteInput i;
    i.name = name;
    i.source = source;
    i.appId = appId;
    i.authenticationType = authentication;
    i.cacheControl = cacheControl;
    i.description = description;
    ports.routes.create(createCommand(t, operator, "", i));
    r.routes++;
  }

  host("production", "Production", "app-host", 100, "Applications of the productive launchpad", ["prod"]);
  host("sandbox", "Sandbox", "app-host", 20, "Experiments of the UI team", ["dev"]);
  host("approuter", "Application Router", "app-runtime", 1, "Reads the content for the managed application router",
    ["runtime"]);

  // deployed: 1.0.0 deprecated by 1.1.0, 1.2.0-rc.1 in progress
  app("orders", "production", "Manage Orders", "private", "Create, change and track sales orders", ["sales", "fiori"]);
  deploy("orders", version_("orders", "1.0.0", "Manage Orders", "First release"), "Go-live");
  deploy("orders", version_("orders", "1.1.0", "Manage Orders", "Mass changes and export"), "Sprint 14");
  version_("orders", "1.2.0-rc.1", "Manage Orders", "Release candidate with the new object page");

  // public: the launchpad answers "/" without authentication
  app("launchpad", "production", "Launchpad", "public", "Entry page with the tiles of all applications", ["portal"]);
  deploy("launchpad", version_("launchpad", "2.0.0", "Launchpad", "Spaces and pages"), "Launchpad 2.0");

  // undeployed: its route answers 404 (notification)
  app("hr-portal", "production", "HR Portal", "private", "Leave requests and time sheets", ["hr"]);
  deploy("hr-portal", version_("hr-portal", "0.9.0", "HR Portal", "Pilot"), "Pilot for the HR department");
  ports.apps.undeploy(t, HtmlAppId("hr-portal"), "Pilot finished: waiting for the works council", developer);
  r.deployments++;

  // a version without its entry point: the deployment fails (notification)
  app("reporting", "production", "Sales Reporting", "private", "Charts of the sales figures", ["analytics"]);
  auto broken = version_("reporting", "0.1.0", "Sales Reporting", "Charts only, the entry page is missing",
    ["index.html"]);
  try
    deploy("reporting", broken, "First try");
  catch (HtmlRepositoryException) {
  }

  // a suspended host: its content is not served
  app("playground", "sandbox", "Playground", "public", "Try out UI5 controls", ["dev"]);
  deploy("playground", version_("playground", "0.1.0", "Playground", "Buttons and tables"), "");

  route("Launchpad", "/", "launchpad", "none", "public, max-age=60", "Entry page of the portal");
  route("Orders", "/orders", "orders", "xsuaa", "", "Manage Orders application");
  route("HR", "/hr", "hr-portal", "xsuaa", "", "HR portal (pilot finished)");
  ports.hosts.suspend(t, AppHostId("sandbox"), "Quarterly clean-up of the sandbox", operator);
  return r;
}
