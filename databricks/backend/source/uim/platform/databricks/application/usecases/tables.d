/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Unity Catalog tables (Develop; others' tables: Manage). The three-level
/// name is unique within the workspace and, like the table type, cannot
/// change; external tables need a storage location, views a definition.
module uim.platform.databricks.application.usecases.tables;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageTablesUseCase : OwnedResourceInteractor!(DeltaTable, DeltaTableId, TableInput), IManageTables {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(DeltaTable, DeltaTableId) store() {
    return repos.tables;
  }

  protected override string term() {
    return "table";
  }

  protected override string eventPrefix() {
    return "table";
  }

  protected override string[] immutableAttributes() {
    return ["workspaceId", "catalogName", "schemaName", "tableName", "tableType"];
  }

  protected override TableInput toInput(const DeltaTable e) {
    return TableInput(e.workspaceId.value, e.catalogName, e.schemaName, e.tableName, cast(string) e.tableType,
      cast(string) e.format, e.storageLocation, e.viewDefinition, e.columns.dup, e.comment);
  }

  protected override void fromInput(TenantId t, ref DeltaTable e, TableInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.catalogName = i.catalogName.strip.length ? i.catalogName.strip : "main";
    e.schemaName = i.schemaName.strip.length ? i.schemaName.strip : "default";
    e.tableName = i.tableName.strip;
    e.tableType = parseDomainEnumOr!TableType(i.tableType, TableType.managed, "tableType");
    e.format = parseDomainEnumOr!TableFormat(i.format, TableFormat.delta, "format");
    e.storageLocation = i.storageLocation.strip;
    e.viewDefinition = i.viewDefinition.strip;
    e.columns = cleanList(i.columns);
    e.comment = i.comment.strip;
  }

  protected override void beforeSave(TenantId t, ref DeltaTable e, bool creating, const string[] changed,
    const Caller caller) {
    auto name = e.fullName;
    if (taken(t, e, (const DeltaTable o) => o.fullName == name))
      throw DbxException.ruleViolation("rule.tableExists", name);
  }
}
