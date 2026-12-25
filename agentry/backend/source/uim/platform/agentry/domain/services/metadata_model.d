/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules of Agentry application metadata and the compiler that turns the
/// elements of an app definition into its metadata document.
module uim.platform.agentry.domain.services.metadata_model;

import std.ascii : isAlphaNum, isAlpha;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class MetadataModel {
  /// Application wide elements, which do not belong to a module.
  static bool isGlobal(MetadataType type) {
    switch (type) {
    case MetadataType.module_, MetadataType.dataTable, MetadataType.complexTable, MetadataType.style,
        MetadataType.globalSetting:
      return true;
    default:
      return false;
    }
  }

  static bool isIdentifier(string name) {
    return name.length > 0 && name.length <= 64 && isAlpha(name[0]) && name.all!(c => c < 128 && (isAlphaNum(cast(char) c)
        || c == '_'));
  }

  /// Rules of a single element.
  static string[] validate(const MetadataObject e) {
    string[] errors;
    if (e.definitionId.isNull)
      errors ~= "definitionId is required";
    if (!isIdentifier(e.name))
      errors ~= "name must start with a letter and contain only letters, digits and _";
    if (isGlobal(e.type) && e.moduleName.length)
      errors ~= "elements of the type " ~ enumValue(e.type) ~ " do not belong to a module";
    if (!isGlobal(e.type) && e.moduleName.length == 0)
      errors ~= "moduleName is required for the type " ~ enumValue(e.type);

    Json c = Json.undefined;
    try
      c = parseJsonString(e.configuration.length ? e.configuration : "{}");
    catch (Exception)
      errors ~= "configuration is not valid JSON";
    if (c.type == Json.Type.undefined)
      return errors;
    if (c.type != Json.Type.object)
      return errors ~ "configuration must be a JSON object";

    void need(string key) {
      if (c.fieldString(key).length == 0)
        errors ~= "configuration." ~ key ~ " is required for the type " ~ enumValue(e.type);
    }

    void oneOf(string key, string[] values) {
      if (!values.canFind(c.fieldString(key)))
        errors ~= "configuration." ~ key ~ " must be one of " ~ values.join(", ");
    }

    switch (e.type) {
    case MetadataType.object:
      need("keyProperty");
      string[] names;
      foreach (p; listOf(c, "properties")) {
        auto n = p.type == Json.Type.object ? p.fieldString("name") : "";
        if (!isIdentifier(n) || names.canFind(n))
          errors ~= "configuration.properties need unique, valid names";
        names ~= n;
      }
      if (c.fieldString("keyProperty").length && !names.canFind(c.fieldString("keyProperty")))
        errors ~= "configuration.keyProperty is not one of the properties";
      break;
    case MetadataType.transaction:
      need("object");
      oneOf("operation", ["add", "edit", "delete"]);
      break;
    case MetadataType.fetch:
      need("object");
      break;
    case MetadataType.action:
      if (listOf(c, "steps").length == 0)
        errors ~= "configuration.steps needs at least one step";
      break;
    case MetadataType.rule:
      need("expression");
      break;
    case MetadataType.step:
      oneOf("connection", ["java", "sql", "http", "file"]);
      break;
    case MetadataType.dataTable, MetadataType.complexTable:
      need("keyField");
      break;
    default:
    }
    return errors.uniq.array;
  }

  /// Rules across the elements of one definition.
  static string[] validateReferences(const MetadataObject[] elements) {
    string[] errors;
    bool exists(MetadataType type, string moduleName, string name) {
      return elements.any!(e => e.type == type && e.moduleName == moduleName && e.name == name);
    }

    foreach (ref e; elements) {
      auto label = enumValue(e.type) ~ " '" ~ (e.moduleName.length ? e.moduleName ~ "." : "") ~ e.name ~ "'";
      if (e.moduleName.length && !exists(MetadataType.module_, "", e.moduleName))
        errors ~= label ~ ": module '" ~ e.moduleName ~ "' does not exist";
      auto c = parseJsonString(e.configuration.length ? e.configuration : "{}");
      auto object = c.fieldString("object");
      if (object.length && [MetadataType.transaction, MetadataType.fetch, MetadataType.screenSet].canFind(e.type)
        && !exists(MetadataType.object, e.moduleName, object))
        errors ~= label ~ ": object '" ~ object ~ "' does not exist";
      if (e.type == MetadataType.fetch)
        foreach (s; c.fieldStrings("steps"))
          if (!exists(MetadataType.step, e.moduleName, s))
            errors ~= label ~ ": step '" ~ s ~ "' does not exist";
      if (e.type == MetadataType.action)
        foreach (s; listOf(c, "steps"))
          foreach (type; [MetadataType.transaction, MetadataType.fetch, MetadataType.screenSet, MetadataType.report]) {
            auto target = s.type == Json.Type.object ? s.fieldString(enumValue(type)) : "";
            if (target.length && !exists(type, e.moduleName, target))
              errors ~= label ~ ": " ~ enumValue(type) ~ " '" ~ target ~ "' does not exist";
          }
    }
    return errors;
  }

  /// The metadata document: global elements by type, module elements by module and type.
  static Json compile(const MetadataObject[] elements, string schemaVersion) {
    auto sorted = elements.dup.sort!((a, b) => a.position != b.position ? a.position < b.position : a.name < b.name).array;
    Json describe(const MetadataObject e) {
      auto j = parseJsonString(e.configuration.length ? e.configuration : "{}");
      j["name"] = e.name;
      if (e.displayName.length)
        j["displayName"] = e.displayName;
      if (e.description.length)
        j["description"] = e.description;
      return j;
    }

    void collect(ref Json target, string moduleName) {
      foreach (type; [EnumMembers!MetadataType]) {
        if (type == MetadataType.module_)
          continue;
        auto list = Json.emptyArray;
        foreach (ref e; sorted)
          if (e.type == type && e.moduleName == moduleName)
            list ~= describe(e);
        if (list.length)
          target[enumValue(type) ~ "s"] = list;
      }
    }

    auto doc = Json.emptyObject;
    doc["schemaVersion"] = schemaVersion.length ? schemaVersion : "1.0";
    collect(doc, "");
    auto modules = Json.emptyArray;
    foreach (ref m; sorted) {
      if (m.type != MetadataType.module_)
        continue;
      auto j = describe(m);
      collect(j, m.name);
      modules ~= j;
    }
    doc["modules"] = modules;
    return doc;
  }

  private static Json[] listOf(Json c, string key) {
    auto v = key in c;
    return v !is null && v.type == Json.Type.array ? v.get!(Json[]) : null;
  }
}

///
unittest {
  mixin(ShowTest!("MetadataModel"));

  MetadataObject make(MetadataType type, string name, string module_, string config) {
    MetadataObject e;
    e.definitionId = AppDefinitionId("d");
    e.type = type;
    e.name = name;
    e.moduleName = module_;
    e.configuration = config;
    return e;
  }

  auto mod = make(MetadataType.module_, "WorkManager", "", "{}");
  auto obj = make(MetadataType.object, "WorkOrder", "WorkManager",
    `{"keyProperty": "id", "properties": [{"name": "id", "type": "string"}, {"name": "status", "type": "string"}]}`);
  auto edit = make(MetadataType.transaction, "EditOrder", "WorkManager", `{"object": "WorkOrder", "operation": "edit"}`);
  foreach (e; [mod, obj, edit])
    assert(MetadataModel.validate(e) == [], MetadataModel.validate(e).join);
  assert(MetadataModel.validateReferences([mod, obj, edit]) == []);
  assert(MetadataModel.validateReferences([mod, edit]).length == 1);

  auto doc = MetadataModel.compile([edit, obj, mod], "2.0");
  assert(doc["schemaVersion"].get!string == "2.0");
  assert(doc["modules"][0]["transactions"][0]["object"].get!string == "WorkOrder");

  assert(MetadataModel.validate(make(MetadataType.transaction, "T", "M", `{"object": "X", "operation": "drop"}`)).length == 1);
  assert(MetadataModel.validate(make(MetadataType.rule, "1x", "", `[]`)).length == 3);
  assert(MetadataModel.validate(make(MetadataType.object, "O", "M", `{"keyProperty": "k"}`)).length == 1);
}
