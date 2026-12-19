/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "keystoreId" can
/// therefore be filtered without mapping). Secrets are stored sealed.
module uim.platform.keystore.persistence.records.collections;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

enum Collections : string {
  keystores = "kst.keystores",
  entries = "kst.entries",
  passwords = "kst.passwords",
  tenants = "kst.tenants",
  roles = "kst.roles",
  users = "kst.users",
  logs = "kst.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
