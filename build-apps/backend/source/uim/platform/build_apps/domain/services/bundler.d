/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The bundle of a build: one JSON document with the complete definition of an
/// application (the input of a runtime). Credentials are never part of it.
module uim.platform.build_apps.domain.services.bundler;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Format of the bundle.
enum string bundleFormat = "uim.buildapps/1";

Json bundleOf(ApplicationSnapshot s, BuildTarget target, string version_, string buildConfig, long builtAt) {
  auto app = s.application;
  void put(ref Json j, string key, string document) {
    auto d = jsonOrUndefined(document);
    if (d.type != Json.Type.undefined)
      j[key] = d;
  }

  auto b = Json.emptyObject;
  b["format"] = bundleFormat;
  b["target"] = cast(string) target;
  b["version"] = version_;
  b["builtAt"] = isoTimeText(builtAt);
  auto a = Json.emptyObject;
  a["id"] = app.id.value;
  a["name"] = app.name;
  a["description"] = app.description;
  a["type"] = cast(string) app.appType;
  a["icon"] = app.iconUrl;
  a["defaultLanguage"] = app.defaultLanguage;
  a["languages"] = textsRecord(app.supportedLanguages);
  put(a, "theme", app.themeConfig);
  put(a, "variables", app.globalVariables);
  put(a, "buildConfig", buildConfig);
  b["application"] = a;

  auto pages = Json.emptyArray;
  string[] used;
  foreach (p; s.pages) {
    auto j = Json.emptyObject;
    j["id"] = p.id.value;
    j["name"] = p.name;
    j["type"] = cast(string) p.pageType;
    j["route"] = p.route;
    j["start"] = p.isStartPage;
    put(j, "layout", p.layoutConfig);
    put(j, "components", p.componentTree);
    put(j, "styles", p.styleOverrides);
    put(j, "variables", p.pageVariables);
    pages ~= j;
    foreach (id; p.componentIds)
      if (!used.canFind(id))
        used ~= id;
  }
  b["pages"] = pages;

  auto components = Json.emptyArray; // only the ones the pages use
  foreach (c; s.components)
    if (used.canFind(c.id.value)) {
      auto j = Json.emptyObject;
      j["id"] = c.id.value;
      j["name"] = c.name;
      j["category"] = cast(string) c.category;
      j["version"] = c.version_;
      put(j, "properties", c.properties);
      put(j, "styles", c.styleProperties);
      put(j, "events", c.eventBindings);
      put(j, "data", c.dataBindings);
      put(j, "children", c.childComponents);
      components ~= j;
    }
  b["components"] = components;

  auto entities = Json.emptyArray;
  foreach (e; s.entities) {
    auto j = Json.emptyObject;
    j["id"] = e.id.value;
    j["name"] = e.name;
    j["primaryKey"] = e.primaryKey;
    put(j, "fields", e.fields);
    put(j, "indexes", e.indexes);
    put(j, "validation", e.validationRules);
    put(j, "defaults", e.defaultValues);
    put(j, "relations", e.relations);
    entities ~= j;
  }
  b["entities"] = entities;

  auto connections = Json.emptyArray;
  foreach (c; s.connections) {
    auto j = Json.emptyObject;
    j["id"] = c.id.value;
    j["name"] = c.name;
    j["type"] = cast(string) c.connectionType;
    j["authentication"] = cast(string) c.authMethod;
    if (c.usesDestination)
      j["destination"] = c.destinationName;
    else
      j["url"] = c.baseUrl;
    j["path"] = c.basePath;
    put(j, "headers", c.headers);
    put(j, "query", c.queryParams);
    put(j, "mapping", c.responseMapping);
    connections ~= j;
  }
  b["connections"] = connections;

  auto flows = Json.emptyArray;
  foreach (f; s.flows)
    if (f.status == FlowStatus.active) {
      auto j = Json.emptyObject;
      j["id"] = f.id.value;
      j["name"] = f.name;
      j["trigger"] = cast(string) f.trigger;
      if (!f.pageId.isNull)
        j["page"] = f.pageId.value;
      put(j, "triggerConfig", f.triggerConfig);
      put(j, "nodes", f.nodes);
      put(j, "connections", f.connections);
      put(j, "variables", f.variables);
      put(j, "errorHandler", f.errorHandler);
      flows ~= j;
    }
  b["flows"] = flows;
  return b;
}

///
unittest {
  ApplicationSnapshot s;
  s.application.name = "Shop";
  UIComponent card, unused;
  card.id = UIComponentId("card");
  unused.id = UIComponentId("map");
  s.components = [card, unused];
  Page p;
  p.componentTree = `[{"component":"card"}]`;
  s.pages = [p];
  DataConnection c;
  c.baseUrl = "https://erp.example.com";
  c.credentials = "enc:v1:topsecret";
  s.connections = [c];
  auto b = bundleOf(s, BuildTarget.web, "1.2.0", `{"minify":true}`, 0);
  assert(b["components"].length == 1 && b["version"].get!string == "1.2.0");
  assert(b["application"]["buildConfig"]["minify"].get!bool);
  assert(!b.toString.canFind("topsecret") && !b.toString.canFind("credentials"), "no secrets in a bundle");
}
