/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "profileId" or
/// "sha256" can therefore be filtered without mapping).
module uim.platform.integration_suite.persistence.records.collections;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum Collections : string {
  packages = "isu.packages",
  flows = "isu.flows",
  mappings = "isu.mappings",
  apiProxies = "isu.apiProxies",
  apiProducts = "isu.apiProducts",
  queues = "isu.queues",
  subscriptions = "isu.subscriptions",
  partners = "isu.partners",
  messages = "isu.messages",
  webhooks = "isu.webhooks",
  accounts = "isu.accounts",
  tenants = "isu.tenants",
  roles = "isu.roles",
  users = "isu.users",
  logs = "isu.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
