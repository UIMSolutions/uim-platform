/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.logistic_management.ports.repositories.repositories;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

interface ICarrierRepository : ILgmRepository!(Carrier, CarrierId) {
}

interface ILocationRepository : ILgmRepository!(Location, LocationId) {
}

interface IFreightOrderRepository : ILgmRepository!(FreightOrder, FreightOrderId) {
}

interface IShipmentRepository : ILgmRepository!(Shipment, ShipmentId) {
}

interface IDeliveryRepository : ILgmRepository!(Delivery, DeliveryId) {
}

interface IDeliveryItemRepository : ILgmRepository!(DeliveryItem, DeliveryItemId) {
}

interface IWarehouseOrderRepository : ILgmRepository!(WarehouseOrder, WarehouseOrderId) {
}

interface IWarehouseTaskRepository : ILgmRepository!(WarehouseTask, WarehouseTaskId) {
}

interface IRoleRepository : ILgmRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ILgmRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ILgmRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct LgmRepositories {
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
