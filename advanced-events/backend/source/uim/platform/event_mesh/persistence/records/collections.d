/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "queueId" can
/// therefore be filtered without mapping). Secrets are stored sealed.
module uim.platform.event_mesh.persistence.records.collections;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

enum Collections : string {
  brokers = "aem.brokers",
  queues = "aem.queues",
  topics = "aem.topics",
  subscriptions = "aem.subscriptions",
  schemas = "aem.schemas",
  applications = "aem.applications",
  bridges = "aem.bridges",
  messages = "aem.messages",
  tenants = "aem.tenants",
  roles = "aem.roles",
  users = "aem.users",
  logs = "aem.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
