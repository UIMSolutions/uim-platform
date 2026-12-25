/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.data_table;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Reference data kept on the clients (Agentry data table / complex table).
/// Every change of the records increments the revision, so a client only
/// downloads tables that are newer than its copy.
struct DataTable {
  mixin TenantEntity!(DataTableId);

  MobileApplicationId applicationId;
  string name;
  string description;
  DataTableKind kind = DataTableKind.data;
  BackendConnectionId connectionId; /// source system (optional)
  string keyField = "id";
  string records = "[]"; /// JSON array of objects, each with a unique keyField
  @readOnly int recordCount;
  @readOnly int revision;
  @readOnly long refreshedAt;
  bool isActive = true;
}
