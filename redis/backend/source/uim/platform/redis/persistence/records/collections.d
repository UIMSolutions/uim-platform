/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "instanceId" or
/// "planId" can therefore be filtered without mapping).
module uim.platform.redis.persistence.records.collections;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

enum Collections : string {
  plans = "rds.plans",
  instances = "rds.instances",
  bindings = "rds.bindings",
  accessRules = "rds.accessRules",
  backups = "rds.backups",
  cacheEntries = "rds.cacheEntries",
  roles = "rds.roles",
  users = "rds.users",
  logs = "rds.logs"
}
