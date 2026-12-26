/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.kyma.persistence.records.collections;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Technical collection (table) names of the Kyma service.
enum KymaCollections : string {
  environments = "environments",
  namespaces = "namespaces",
  functions = "functions",
  apiRules = "api_rules",
  serviceInstances = "service_instances",
  serviceBindings = "service_bindings",
  subscriptions = "subscriptions",
  modules = "modules",
  applications = "applications",
  users = "users",
  roles = "roles",
  tenants = "tenants",
  notifications = "notifications",
  files = "files",
}

/// Version of the snapshot record layout. Increment on breaking changes.
enum int kymaRecordSchemaVersion = 1;

/// A snapshot file: { "schemaVersion": 1, "collection": "...", "records": [ ... ] }
struct SnapshotEnvelope {
  string collection;
  Json[] records;

  Json toJson() const {
    auto arr = Json.emptyArray;
    foreach (r; records)
      arr ~= r;
    return Json.emptyObject
      .set("schemaVersion", kymaRecordSchemaVersion)
      .set("collection", collection)
      .set("records", arr);
  }

  static SnapshotEnvelope fromJson(string collection, Json json) {
    SnapshotEnvelope env;
    env.collection = collection;
    if (json.type == Json.Type.object && "records" in json && json["records"].type == Json.Type.array)
      foreach (r; json["records"].get!(Json[]))
        env.records ~= r;
    return env;
  }
}
