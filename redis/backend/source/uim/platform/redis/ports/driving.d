/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.redis.ports.driving;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct RdsPorts {
  // master data
  IManageCarriers carriers;
  IManageLocations locations;
  // transportation, deliveries, warehouse
  IManageFreightOrders freightOrders;
  IManageShipments shipments;
  IManageDeliveries deliveries;
  IManageDeliveryItems deliveryItems;
  IManageWarehouseOrders warehouseOrders;
  IManageWarehouseTasks warehouseTasks;
  IHousekeeping housekeeping;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IRdsStatisticsService statistics;
}
