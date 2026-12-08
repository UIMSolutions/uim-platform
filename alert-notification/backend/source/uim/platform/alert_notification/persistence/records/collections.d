/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "eventId" or
/// "actionId" can therefore be filtered without mapping).
module uim.platform.alert_notification.persistence.records.collections;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

enum Collections : string {
  conditions = "ans.conditions",
  actions = "ans.actions",
  subscriptions = "ans.subscriptions",
  events = "ans.events",
  deliveries = "ans.deliveries",
  roles = "ans.roles",
  users = "ans.users",
  logs = "ans.logs"
}
