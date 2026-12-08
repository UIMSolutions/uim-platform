/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.redis.ports.repositories.repositories;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

interface ICarrierRepository : IRdsRepository!(Carrier, CarrierId) {
}

interface ILocationRepository : IRdsRepository!(Location, LocationId) {
}

interface IFreightOrderRepository : IRdsRepository!(FreightOrder, FreightOrderId) {
}

interface IShipmentRepository : IRdsRepository!(Shipment, ShipmentId) {
}

interface IDeliveryRepository : IRdsRepository!(Delivery, DeliveryId) {
}

interface IDeliveryItemRepository : IRdsRepository!(DeliveryItem, DeliveryItemId) {
}

interface IWarehouseOrderRepository : IRdsRepository!(WarehouseOrder, WarehouseOrderId) {
}

interface IWarehouseTaskRepository : IRdsRepository!(WarehouseTask, WarehouseTaskId) {
}

interface IRoleRepository : IRdsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IRdsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IRdsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct RdsRepositories {
  ICarrierRepository carriers;
  ILocationRepository locations;
  IFreightOrderRepository freightOrders;
  IShipmentRepository shipments;
  IDeliveryRepository deliveries;
  IDeliveryItemRepository deliveryItems;
  IWarehouseOrderRepository warehouseOrders;
  IWarehouseTaskRepository warehouseTasks;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
