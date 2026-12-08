/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.logistic_management.application.dtos.results;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long cancelledDocuments; /// documents cancelled longer than the retention ago (with items and tasks)
}

struct SeedResult {
  long carriers;
  long locations;
  long freightOrders;
  long shipments;
  long deliveries;
  long deliveryItems;
  long warehouseOrders;
  long warehouseTasks;
}
