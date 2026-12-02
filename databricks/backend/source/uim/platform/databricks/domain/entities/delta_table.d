/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Unity Catalog table of a workspace: managed or external Delta (or
/// Parquet, CSV, …) table, or a view. Its three-level name
/// catalog.schema.table is unique within the workspace.
module uim.platform.databricks.domain.entities.delta_table;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct DeltaTable {
  mixin TenantEntity!DeltaTableId;

  WorkspaceId workspaceId;
  string catalogName = "main";
  string schemaName = "default";
  string tableName;
  TableType tableType = TableType.managed;
  TableFormat format = TableFormat.delta;
  string storageLocation; /// external tables
  string viewDefinition; /// views: the SQL query
  string[] columns; /// "name TYPE" (e.g. "order_id BIGINT")
  string comment;

  /// "catalog.schema.table" (lower case, as Unity Catalog shows it).
  string fullName() const {
    return (catalogName ~ "." ~ schemaName ~ "." ~ tableName).toLower;
  }

  void validate() const {
    requireId(id.value, "id");
    requireId(workspaceId.value, "workspaceId");
    requireIdentifier(catalogName, "catalogName");
    requireIdentifier(schemaName, "schemaName");
    requireIdentifier(tableName, "tableName");
    requireOptionalStorageLocation(storageLocation, "storageLocation");
    final switch (tableType) {
    case TableType.external:
      if (storageLocation.strip.length == 0)
        throw DbxException.ruleViolation("rule.externalNeedsLocation");
      break;
    case TableType.managed:
      if (storageLocation.strip.length)
        throw DbxException.ruleViolation("rule.managedNoLocation");
      break;
    case TableType.view:
      if (storageLocation.strip.length)
        throw DbxException.ruleViolation("rule.managedNoLocation");
      if (viewDefinition.strip.length == 0)
        throw DbxException.ruleViolation("rule.viewNeedsDefinition");
      break;
    }
    requireMaxLength(viewDefinition, 16_384, "viewDefinition");
    requireMaxLength(comment, 2000, "comment");
    if (columns.length > 1000)
      throw DbxException.invalid("error.range", "@field.columns", "0", "1000");
    foreach (c; columns)
      requireMaxLength(c, 512, "columns");
  }
}

///
unittest {
  DeltaTable t;
  t.id = DeltaTableId("t");
  t.workspaceId = WorkspaceId("w");
  t.catalogName = "Sales";
  t.tableName = "orders";
  t.validate();
  assert(t.fullName == "sales.default.orders");
  t.tableType = TableType.external;
  assert(failsWith(DbxErrorKind.ruleViolation, () { t.validate(); }));
  t.storageLocation = "s3://lake/orders";
  t.validate();
  t.tableType = TableType.view;
  assert(failsWith(DbxErrorKind.ruleViolation, () { t.validate(); }));
  t.tableName = "1bad";
  assert(failsWith(DbxErrorKind.invalid, () { t.validate(); }));
}
