/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "keyStoreId" can
/// therefore be filtered without mapping). Secrets are stored sealed.
module uim.platform.destination.persistence.records.collections;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum Collections : string {
  destinations = "dst.destinations",
  fragments = "dst.fragments",
  certificates = "dst.certificates",
  tenants = "dst.tenants",
  roles = "dst.roles",
  users = "dst.users",
  logs = "dst.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
