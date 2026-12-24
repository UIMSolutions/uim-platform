/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A database of an account. A dropped database can be restored for
/// retentionDays (time travel); the housekeeping removes it afterwards.
module uim.platform.snowflake.domain.entities.snowflake_database;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakeDatabase {
  mixin TenantEntity!SnowflakeDatabaseId;

  SnowflakeAccountId accountId;
  string name;
  string comment;
  int retentionDays = 1; /// 0 … 90
  string metadata; /// JSON object as text
  DatabaseStatus status = DatabaseStatus.active;
  long droppedAt; /// 0 unless dropped (computed)

  bool isDropped() const {
    return status == DatabaseStatus.dropped;
  }

  /// End of the time travel of a dropped database (0 = not dropped).
  long restorableUntil() const {
    return isDropped ? plusDays(droppedAt, retentionDays) : 0;
  }

  bool isExpired(long now) const {
    return isDropped && now > restorableUntil;
  }

  void validate() const {
    requireId(accountId.value, "accountId");
    requireName(name);
    requireMaxLength(comment, maxDescriptionLength, "comment");
    requireRange(retentionDays, 0, 90, "retentionDays");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

///
unittest {
  SnowflakeDatabase d;
  d.accountId = SnowflakeAccountId("analytics");
  d.name = "SALES";
  d.validate();
  assert(!d.isExpired(long.max) && d.restorableUntil == 0);
  d.status = DatabaseStatus.dropped;
  d.droppedAt = plusDays(0, 10);
  assert(!d.isExpired(plusDays(0, 11)) && d.isExpired(plusDays(0, 11) + 1));
  d.retentionDays = 91;
  assert(failsWith(SnowflakeErrorKind.invalid, () { d.validate(); }));
}
