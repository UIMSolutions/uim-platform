/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.persistence.records.collections;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Technical collection (table) names of the Agentry service.
enum AgentryCollections : string {
  mobileApplications = "mobile_applications",
  appDefinitions = "app_definitions",
  appVersions = "app_versions",
  devices = "devices",
  syncSessions = "sync_sessions",
  backendConnections = "backend_connections",
  deployments = "deployments",
  metadataObjects = "metadata_objects",
  dataTables = "data_tables",
  transmitConfigurations = "transmit_configurations",
  clientTransactions = "client_transactions",
  pushMessages = "push_messages",
  users = "users",
  roles = "roles",
  tenants = "tenants",
  notifications = "notifications",
  auditLog = "audit_log",
  files = "files",
}

/// Version of the snapshot record layout. Increment on breaking changes.
enum int agentryRecordSchemaVersion = 1;

/// A snapshot file: { "schemaVersion": 1, "collection": "...", "records": [ ... ] }
struct SnapshotEnvelope {
  string collection;
  Json[] records;

  Json toJson() const {
    auto arr = Json.emptyArray;
    foreach (r; records)
      arr ~= r;
    return Json.emptyObject
      .set("schemaVersion", agentryRecordSchemaVersion)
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
