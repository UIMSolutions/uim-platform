/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Databricks SQL warehouse (classic, pro or serverless) for BI tools
/// and SQL jobs. Stops automatically after autoStopMinutes without queries.
module uim.platform.databricks.domain.entities.sql_warehouse;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct SqlWarehouse {
  mixin TenantEntity!SqlWarehouseId;

  WorkspaceId workspaceId;
  string name;
  string description;
  WarehouseType warehouseType = WarehouseType.pro;
  WarehouseSize size = WarehouseSize.small;
  WarehouseState state = WarehouseState.stopped;
  int minClusters = 1;
  int maxClusters = 1;
  int autoStopMinutes = 45; /// 0 = never (not for serverless)
  bool photonEnabled = true;
  string[] tags;
  long startedAt;
  long stoppedAt;
  long lastActivityAt;

  bool isActive() const {
    return state == WarehouseState.running || state == WarehouseState.starting;
  }

  /// Serverless warehouses may stop after 5 minutes; the others after 10.
  int minimumAutoStop() const {
    return warehouseType == WarehouseType.serverless ? 5 : 10;
  }

  bool isIdleAt(long now) const {
    return state == WarehouseState.running && autoStopMinutes > 0 && lastActivityAt > 0
      && plusSeconds(lastActivityAt, autoStopMinutes * 60L) < now;
  }

  /// JDBC URL of the warehouse in its workspace.
  string jdbcUrl(string workspaceUrl) const {
    auto host = workspaceUrl.startsWith("https://") ? workspaceUrl["https://".length .. $] : workspaceUrl;
    return "jdbc:databricks://" ~ host.stripRight("/") ~ ":443/default;transportMode=http;ssl=1;AuthMech=3;httpPath=/sql/1.0/warehouses/"
      ~ id.value;
  }

  void validate() const {
    requireId(id.value, "warehouseId");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireRange(minClusters, 1, 30, "minClusters");
    requireRange(maxClusters, 1, 30, "maxClusters");
    if (minClusters > maxClusters)
      throw DbxException.ruleViolation("rule.clusterRange", minClusters.to!string, maxClusters.to!string);
    if (autoStopMinutes < 0 || autoStopMinutes > 10_080 || (autoStopMinutes > 0 && autoStopMinutes < minimumAutoStop)
      || (autoStopMinutes == 0 && warehouseType == WarehouseType.serverless))
      throw DbxException.ruleViolation("rule.autoStop", minimumAutoStop.to!string);
    requireTags(tags);
  }
}

///
unittest {
  SqlWarehouse w;
  w.id = SqlWarehouseId("bi");
  w.workspaceId = WorkspaceId("ws");
  w.name = "BI";
  w.validate();
  w.minClusters = 3;
  assert(failsWith(DbxErrorKind.ruleViolation, () { w.validate(); }));
  w.minClusters = 1;
  w.warehouseType = WarehouseType.serverless;
  w.autoStopMinutes = 0;
  assert(failsWith(DbxErrorKind.ruleViolation, () { w.validate(); }), "serverless must stop");
  w.autoStopMinutes = 5;
  w.validate();
  assert(w.jdbcUrl("https://ws.cloud.databricks.com").endsWith("httpPath=/sql/1.0/warehouses/bi"));
}
