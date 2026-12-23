/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A data entity of an application: its fields are a JSON array of
/// {"name", "type", "required"?, …}; the primary key names one of them.
module uim.platform.build_apps.domain.entities.data_entity;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct DataEntity {
  mixin TenantEntity!DataEntityId;

  ApplicationId applicationId;
  string name;
  string description;
  EntityStatus status = EntityStatus.draft;
  string fields; /// JSON array
  string primaryKey;
  string indexes; /// JSON array
  string validationRules; /// JSON array
  string defaultValues; /// JSON object
  string relations; /// JSON array

  /// The names of the fields.
  string[] fieldNames() const @trusted {
    auto j = jsonOrUndefined(fields);
    string[] names;
    if (j.type == Json.Type.array)
      foreach (f; j.get!(Json[]))
        if (f.isObject && "name" in f && f["name"].type == Json.Type.string)
          names ~= f["name"].get!string;
    return names;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    validateFields();
    requireJson(indexes, JsonKind.array, "indexes");
    requireJson(validationRules, JsonKind.array, "validationRules");
    requireJson(defaultValues, JsonKind.object, "defaultValues");
    requireJson(relations, JsonKind.array, "relations");
  }

  private void validateFields() const @trusted {
    auto j = requireJson(fields, JsonKind.array, "fields");
    string[] names;
    if (j.type == Json.Type.array)
      foreach (f; j.get!(Json[])) {
        if (!f.isObject || "name" !in f || f["name"].type != Json.Type.string || f["name"].get!string.strip.length == 0)
          throw BuildAppsException.invalid("error.fieldName");
        auto fieldName = f["name"].get!string;
        if (names.any!(n => sameName(n, fieldName)))
          throw BuildAppsException.invalid("error.fieldTwice", fieldName);
        names ~= fieldName;
        parseDomainEnum!FieldType("type" in f && f["type"].type == Json.Type.string ? f["type"].get!string : "", "fieldType");
      }
    if (primaryKey.length && !names.canFind(primaryKey))
      throw BuildAppsException.invalid("error.primaryKey", primaryKey);
  }
}

///
unittest {
  DataEntity e;
  e.name = "Order";
  e.fields = `[{"name":"id","type":"text"},{"name":"total","type":"number"}]`;
  e.primaryKey = "id";
  e.validate();
  assert(e.fieldNames == ["id", "total"]);
  foreach (bad; [`[{"type":"text"}]`, `[{"name":"id","type":"galaxy"}]`, `[{"name":"a","type":"text"},{"name":"A","type":"text"}]`,
      `[{"name":"other","type":"text"}]`]) {
    e.fields = bad;
    assert(failsWith(BuildAppsErrorKind.invalid, () { e.validate(); }), bad);
  }
}
