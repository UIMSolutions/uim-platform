/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A virtual warehouse (compute cluster) of an account. autoSuspend is the idle
/// time in seconds after which it suspends itself (0 = never, it keeps using
/// credits).
module uim.platform.snowflake.domain.entities.snowflake_warehouse;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakeWarehouse {
  mixin TenantEntity!SnowflakeWarehouseId;

  SnowflakeAccountId accountId;
  string name;
  string comment;
  WarehouseSize size = WarehouseSize.xsmall;
  int autoSuspend = 300; /// seconds; 0 = never
  bool autoResume = true;
  string metadata; /// JSON object as text
  WarehouseStatus status = WarehouseStatus.suspended;

  /// Credits per hour at the moment (0 unless it runs).
  int credits() const {
    return status.isRunning ? size.creditsPerHour : 0;
  }

  void validate() const {
    requireId(accountId.value, "accountId");
    requireName(name);
    requireMaxLength(comment, maxDescriptionLength, "comment");
    requireRange(autoSuspend, 0, 604_800, "autoSuspend");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  SnowflakeWarehouse w;
  w.accountId = SnowflakeAccountId("analytics");
  w.name = "ETL_WH";
  w.size = WarehouseSize.medium;
  w.validate();
  assert(w.credits == 0);
  w.status = WarehouseStatus.started;
  assert(w.credits == 4);
  w.autoSuspend = -1;
  assert(failsWith(SnowflakeErrorKind.invalid, () { w.validate(); }));
}
