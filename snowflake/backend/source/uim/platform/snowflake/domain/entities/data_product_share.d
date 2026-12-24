/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A data product of SAP Business Data Cloud shared with an account, optionally
/// through a zero-copy connector.
module uim.platform.snowflake.domain.entities.data_product_share;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct DataProductShare {
  mixin TenantEntity!DataProductShareId;

  SnowflakeAccountId accountId;
  ZerocopyConnectorId connectorId; /// optional
  string dataProductId;
  string shareName;
  string comment;
  int tableCount;
  string metadata; /// JSON object as text
  ShareStatus status = ShareStatus.pending;
  long sharedAt; /// first successful sharing (computed)
  long lastSyncAt; /// (computed)

  bool isActive() const {
    return status == ShareStatus.active;
  }

  /// Active, but not synchronized for more than a day.
  bool isStale(long now) const {
    return isActive && plusDays(lastSyncAt, 1) < now;
  }

  void validate() const {
    requireId(accountId.value, "accountId");
    if (!connectorId.isNull)
      requireId(connectorId.value, "connectorId");
    requireText(dataProductId, "dataProductId");
    requireMaxLength(dataProductId, 200, "dataProductId");
    requireName(shareName, "shareName");
    requireMaxLength(comment, maxDescriptionLength, "comment");
    requireRange(tableCount, 0, 1_000_000, "tableCount");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  DataProductShare s;
  s.accountId = SnowflakeAccountId("analytics");
  s.shareName = "SALES_ORDERS";
  assert(failsWith(SnowflakeErrorKind.invalid, () { s.validate(); }), "the data product is required");
  s.dataProductId = "sap.s4.salesorder.v1";
  s.validate();
  s.status = ShareStatus.active;
  s.lastSyncAt = plusDays(0, 5);
  assert(!s.isStale(plusDays(0, 6)) && s.isStale(plusDays(0, 7)));
}
