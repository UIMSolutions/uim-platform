/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// How the console presents each resource of the registry: navigation, icon and
/// which form fields matter. Fields, columns, types and scopes themselves come
/// from the ResourceRegistry, so new entity fields show up without a change here.
module uim.platform.kyma.presentation.web.catalog;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct UiResource {
  string path; /// ResourceRegistry path and URL segment
  string type; /// type of search hits and notifications, text key type_<type>
  string label; /// text key of the plural
  string group; /// text key of the navigation group
  string icon;
  string[] main; /// form fields that are always visible; the others are "more"
  string[] required;
  string[] fixed; /// cannot be changed later (besides the parent)
  string[string] samples; /// values of a new object
}

const(UiResource)[] uiResources() {
  static const(UiResource)[] all;
  if (all.length == 0)
    all = buildResources();
  return all;
}

/// By path or by type; null if unknown.
const(UiResource)* uiResource(string pathOrType) {
  auto all = uiResources;
  foreach (i; 0 .. all.length)
    if (all[i].path == pathOrType || all[i].type == pathOrType)
      return &all[i];
  return null;
}

/// In the order of the navigation.
private UiResource[] buildResources() {
  return [
    UiResource("environments", "environment", "tabEnvironments", "groupRuntime", "cloud",
      ["name", "description", "plan", "region", "autoScalerMin", "autoScalerMax", "administrators"],
      ["name"], ["name", "plan", "region", "subaccountId"]),
    UiResource("modules", "module", "tabModules", "groupRuntime", "puzzle",
      ["environmentId", "moduleType", "name", "channel", "version"], ["environmentId"], ["name", "moduleType"]),
    UiResource("namespaces", "namespace", "tabNamespaces", "groupRuntime", "folders",
      ["environmentId", "name", "description", "cpuLimit", "memoryLimit", "istioInjection", "labels"],
      ["environmentId", "name"], ["name"]),
    UiResource("applications", "application", "tabApplications", "groupRuntime", "plug-connected",
      ["environmentId", "name", "description", "registrationType"], ["environmentId", "name"], ["name"]),

    UiResource("functions", "function", "tabFunctions", "groupWorkloads", "code",
      ["namespaceId", "name", "runtime", "sourceCode", "dependencies", "minReplicas", "maxReplicas", "envVars"],
      ["namespaceId", "name", "sourceCode", "handler"], ["name"],
      ["sourceCode": "module.exports = {\n  main: async function (event, context) {\n    return \"Hello\";\n  }\n};\n"]),
    UiResource("api-rules", "apirule", "tabApiRules", "groupWorkloads", "world",
      ["namespaceId", "name", "serviceName", "servicePort", "host", "rules"],
      ["namespaceId", "name", "serviceName", "rules"], ["name"],
      ["rules": "[\n  {\n    \"path\": \"/*\",\n    \"methods\": [\"GET\"],\n    \"accessStrategy\": \"noAuth\"\n  }\n]"]),
    UiResource("event-subscriptions", "subscription", "tabSubscriptions", "groupWorkloads", "arrows-exchange",
      ["namespaceId", "name", "source", "eventTypes", "typeEncoding", "sinkServiceName", "sinkUrl"],
      ["namespaceId", "name", "source", "eventTypes"], ["name"]),

    UiResource("service-instances", "serviceinstance", "tabServiceInstances", "groupServices", "database",
      ["namespaceId", "name", "serviceOfferingName", "servicePlanName", "parametersJson"],
      ["namespaceId", "name", "serviceOfferingName", "servicePlanName"], ["name", "serviceOfferingName"]),
    UiResource("service-bindings", "servicebinding", "tabServiceBindings", "groupServices", "key",
      ["serviceInstanceId", "name", "secretName", "parametersJson"], ["serviceInstanceId", "name"], ["name", "secretName"]),
  ];
}

/// In which statuses an action makes sense (null = always). The use cases decide.
string[] statusesOf(string action) {
  switch (action) {
  case "stop":
    return ["running"];
  case "start":
    return ["stopped"];
  case "pause":
    return ["pending", "active", "error"];
  case "resume":
    return ["paused"];
  case "disable":
    return ["enabled", "installing"];
  case "enable":
    return ["disabled", "uninstalling", "error"];
  case "connect":
    return ["disconnected", "error"];
  case "disconnect":
    return ["connected", "pairing", "error"];
  default:
    return null;
  }
}

string actionLabel(string action) {
  return action == "bind" || action == "unbind" ? action ~ "Namespace" : action;
}

string actionIcon(string action) {
  switch (action) {
  case "stop", "pause", "disable", "disconnect", "unbind":
    return "player-pause";
  case "start", "resume", "enable":
    return "player-play";
  default:
    return "plug-connected";
  }
}

/// Text key of a field; modules are named after their type unless they are custom.
string fieldKey(string path, string field) {
  return path == "modules" && field == "name" ? "field_customModuleName" : "field_" ~ field;
}

///
unittest {
  mixin(ShowTest!("console catalog"));

  KymaConfig cfg;
  cfg.storage = "memory";
  auto registry = new ResourceRegistry(buildContainer(cfg).ports);
  void known(string key) {
    foreach (language; supportedLanguages)
      assert(hasWebText(language, key), language ~ ": " ~ key);
  }

  assert(uiResources.length == registry.adapters.length);
  foreach (r; uiResources) {
    auto adapter = registry.byPath(r.path);
    assert(adapter !is null, r.path);
    foreach (key; ["type_" ~ r.type, r.label, r.group])
      known(key);
    foreach (field; r.main ~ r.required ~ r.fixed ~ r.samples.keys)
      assert(adapter.inputFields.any!(f => f.name == field), r.path ~ "." ~ field);
    foreach (field; adapter.inputFields ~ adapter.fields)
      if (field.name != "tenantId")
        known(fieldKey(r.path, field.name));
    foreach (action; adapter.actions)
      known(actionLabel(action.name));
    // every status is translated
    foreach (field; adapter.fields)
      if (field.name == "status")
        foreach (status; field.options)
          known("enum_" ~ status);
  }
  assert(uiResource("apirule") is uiResource("api-rules") && uiResource("nothing") is null);
}
