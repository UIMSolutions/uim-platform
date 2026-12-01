/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "queueId",
/// "printerId", "clientId" or "documentId" can therefore be filtered without
/// mapping).
module uim.platform.print.persistence.records.collections;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum Collections : string {
  queues = "prt.queues",
  printers = "prt.printers",
  documents = "prt.documents",
  clients = "prt.clients",
  tasks = "prt.tasks",
  roles = "prt.roles",
  users = "prt.users",
  logs = "prt.logs"
}
