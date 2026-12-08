/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "eventId" or
/// "actionId" can therefore be filtered without mapping).
module uim.platform.feature_flags.persistence.records.collections;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

enum Collections : string {
  conditions = "ffl.conditions",
  actions = "ffl.actions",
  subscriptions = "ffl.subscriptions",
  events = "ffl.events",
  deliveries = "ffl.deliveries",
  roles = "ffl.roles",
  users = "ffl.users",
  logs = "ffl.logs"
}
