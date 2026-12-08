/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.logistic_management.domain.enumerations.logistics;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// A carrier takes freight orders while active.
enum CarrierStatus : string {
  active = "active",
  inactive = "inactive",
  suspended = "suspended" /// e.g. missing insurance; no new freight orders
}

enum TransportMode : string {
  road = "road",
  rail = "rail",
  sea = "sea",
  air = "air",
  inlandWaterway = "inlandWaterway"
}

/// What a location is (warehouses run warehouse orders).
enum LocationType : string {
  warehouse = "warehouse",
  distributionCenter = "distributionCenter",
  plant = "plant",
  hub = "hub",
  port = "port",
  customer = "customer",
  supplier = "supplier"
}

enum LocationStatus : string {
  active = "active",
  inactive = "inactive"
}

/// Direction of a shipment or delivery.
enum LogisticsDirection : string {
  outbound = "outbound",
  inbound = "inbound"
}

/// draft → planned → inTransit → delivered; draft / planned → cancelled.
enum FreightOrderStatus : string {
  draft = "draft",
  planned = "planned",
  inTransit = "inTransit",
  delivered = "delivered",
  cancelled = "cancelled"
}

/// created → inProgress → shipped → delivered; created / inProgress → cancelled.
enum ShipmentStatus : string {
  created = "created",
  inProgress = "inProgress",
  shipped = "shipped",
  delivered = "delivered",
  cancelled = "cancelled"
}

/// created → picking → packed → shipped → delivered; until packed → cancelled.
enum DeliveryStatus : string {
  created = "created",
  picking = "picking",
  packed = "packed",
  shipped = "shipped",
  delivered = "delivered",
  cancelled = "cancelled"
}

/// created → released → inProgress → completed; until inProgress → cancelled.
enum WarehouseOrderStatus : string {
  created = "created",
  released = "released",
  inProgress = "inProgress",
  completed = "completed",
  cancelled = "cancelled"
}

enum WarehouseTaskType : string {
  picking = "picking", /// from a source bin
  packing = "packing", /// at a packing station (bins optional)
  putaway = "putaway", /// to a destination bin
  transfer = "transfer", /// from a source to a different destination bin
  counting = "counting" /// physical inventory of a source bin
}

/// created → queued → inProgress → confirmed; created → inProgress; until
/// inProgress → cancelled.
enum WarehouseTaskStatus : string {
  created = "created",
  queued = "queued",
  inProgress = "inProgress",
  confirmed = "confirmed",
  cancelled = "cancelled"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  masterData = "masterData", /// carriers, locations
  transportation = "transportation", /// freight orders, shipments
  delivery = "delivery", /// deliveries and their items
  warehouse = "warehouse", /// warehouse orders and tasks
  system = "system" /// start, demo content, housekeeping
}

/// Default unit of measure of items and tasks.
enum string defaultUnit = "PC";
