/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the master data (carriers, locations), the
/// transportation (freight orders, shipments), the deliveries with their
/// items, the warehouse (orders, tasks) and the housekeeping.
module uim.platform.logistic_management.ports.usecases.logistics;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

interface IManageCarriers : IManageResource!(Carrier, CarrierId, CarrierInput) {
  /// active | inactive | suspended (Configure).
  Carrier setStatus(TenantId t, CarrierId id, string status, const Caller caller);
}

interface IManageLocations : IManageResource!(Location, LocationId, LocationInput) {
}

interface IManageFreightOrders : IManageResource!(FreightOrder, FreightOrderId, FreightOrderInput) {
  /// Along the status network (Execute; cancelling: Plan). message: the new status message ("" keeps it).
  FreightOrder setStatus(TenantId t, FreightOrderId id, string status, string message, const Caller caller);
}

interface IManageShipments : IManageResource!(Shipment, ShipmentId, ShipmentInput) {
  Shipment setStatus(TenantId t, ShipmentId id, string status, const Caller caller);
}

interface IManageDeliveries : IManageResource!(Delivery, DeliveryId, DeliveryInput) {
  Delivery setStatus(TenantId t, DeliveryId id, string status, const Caller caller);
}

interface IManageDeliveryItems : IManageResource!(DeliveryItem, DeliveryItemId, DeliveryItemInput) {
}

interface IManageWarehouseOrders : IManageResource!(WarehouseOrder, WarehouseOrderId, WarehouseOrderInput) {
  /// released (queues the tasks), completed (no open task), cancelled (cancels the open tasks) — Plan.
  WarehouseOrder setStatus(TenantId t, WarehouseOrderId id, string status, const Caller caller);
}

interface IManageWarehouseTasks : IManageResource!(WarehouseTask, WarehouseTaskId, WarehouseTaskInput) {
  /// queued | inProgress (Execute) | cancelled (Plan); the order follows.
  WarehouseTask setStatus(TenantId t, WarehouseTaskId id, string status, const Caller caller);
  /// Confirm a task in progress (Execute); the order completes with its last open task.
  WarehouseTask confirm(ConfirmTaskRequest r);
}

/// Periodic clean-up of a tenant.
interface IHousekeeping {
  /// Purge the audit log beyond its retention and remove documents that
  /// were cancelled longer than the cancelled retention ago (with their
  /// items and tasks).
  HousekeepingResult run(TenantId t, UserId actor);
}
