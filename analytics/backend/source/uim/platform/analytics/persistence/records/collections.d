/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "connectionId" can
/// therefore be filtered without mapping). Secrets are stored sealed.
module uim.platform.analytics.persistence.records.collections;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

enum Collections : string {
  connections = "sac.connections",
  assets = "sac.assets",
  tenants = "sac.tenants",
  roles = "sac.roles",
  users = "sac.users",
  logs = "sac.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
