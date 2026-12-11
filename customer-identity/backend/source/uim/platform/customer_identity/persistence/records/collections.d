/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "customerId" or
/// "providerId" can therefore be filtered without mapping).
module uim.platform.customer_identity.persistence.records.collections;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum Collections : string {
  customers = "cid.customers",
  sessions = "cid.sessions",
  identities = "cid.identities",
  statements = "cid.statements",
  consents = "cid.consents",
  events = "cid.events",
  providers = "cid.providers",
  screenSets = "cid.screensets",
  policies = "cid.policies",
  accounts = "cid.accounts",
  tenants = "cid.tenants",
  roles = "cid.roles",
  users = "cid.users",
  logs = "cid.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
