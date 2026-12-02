/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An SAP Business Data Cloud data product shared into the workspace
/// (zero-copy, Delta Sharing): provided by an SAP system, mounted into a
/// Unity Catalog catalog / schema and synchronized on demand.
module uim.platform.databricks.domain.entities.data_product;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct DataProduct {
  mixin TenantEntity!DataProductId;

  WorkspaceId workspaceId;
  string name;
  string description;
  string provider = "SAP"; /// e.g. "SAP S/4HANA Cloud"
  string sourceSystem; /// system id of the BDC formation
  string version_ = "1.0.0";
  DataProductStatus status = DataProductStatus.pending;
  ShareMode shareMode = ShareMode.readOnly;
  string targetCatalog = "sap_bdc";
  string targetSchema;
  string[] tags;
  long lastSyncAt;
  int syncCount;

  void validate() const {
    requireId(id.value, "id");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireText(provider, "provider");
    requireMaxLength(provider, 200, "provider");
    requireMaxLength(sourceSystem, 200, "sourceSystem");
    requireSemver(version_, "version");
    requireIdentifier(targetCatalog, "targetCatalog");
    requireIdentifier(targetSchema, "targetSchema");
    requireTags(tags);
  }
}

///
unittest {
  DataProduct d;
  d.id = DataProductId("sales-orders");
  d.workspaceId = WorkspaceId("w");
  d.name = "Sales Orders";
  d.targetSchema = "sales";
  d.validate();
  d.version_ = "v1";
  assert(failsWith(DbxErrorKind.invalid, () { d.validate(); }));
}
