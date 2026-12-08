/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.logistic_management.ports.services.statistics;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct LgmStatistics {
  TenantId tenantId;
  long carriers;
  long activeCarriers;
  long locations;
  long warehouses; /// active warehouses and distribution centers
  long freightOrders;
  long openFreightOrders; /// draft or planned
  long freightOrdersInTransit;
  long shipments;
  long openShipments; /// created or in progress
  long deliveries;
  long openDeliveries; /// not yet delivered or cancelled
  long overdueDeliveries; /// open and past their planned date
  long warehouseOrders;
  long openWarehouseOrders;
  long openWarehouseTasks;
  long confirmedTasksLast24h;
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface ILgmStatisticsService {
  LgmStatistics compute(TenantId t);
}
