/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "deliveryId",
/// "shipmentId" or "warehouseOrderId" can therefore be filtered without
/// mapping).
module uim.platform.logistic_management.persistence.records.collections;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

enum Collections : string {
  carriers = "lgm.carriers",
  locations = "lgm.locations",
  freightOrders = "lgm.freightOrders",
  shipments = "lgm.shipments",
  deliveries = "lgm.deliveries",
  deliveryItems = "lgm.deliveryItems",
  warehouseOrders = "lgm.warehouseOrders",
  warehouseTasks = "lgm.warehouseTasks",
  roles = "lgm.roles",
  users = "lgm.users",
  logs = "lgm.logs"
}
