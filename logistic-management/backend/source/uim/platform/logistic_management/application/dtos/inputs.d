/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.logistic_management.application.dtos.inputs;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct CarrierInput {
  string name;
  string description;
  string code;
  string status = "active"; /// on create only (later: SetCarrierStatus)
  string[] transportModes;
  string contactEmail;
  string contactPhone;
  string street;
  string postalCode;
  string city;
  string country;
  string taxId;
}

struct LocationInput {
  string name;
  string description;
  string code;
  string locationType = "warehouse";
  string status = "active";
  string street;
  string postalCode;
  string city;
  string country;
}

/// Documents start new (draft / created); their status changes by the
/// status actions only. Dates: ISO date or timestamp, "" = not set.
struct FreightOrderInput {
  string number; /// "" = next of the number range FO-
  string description;
  string originLocationId;
  string destinationLocationId;
  string carrierId;
  string transportMode = "road";
  string statusMessage;
  double weightKg = 0;
  double volumeM3 = 0;
  string plannedDeparture;
  string plannedArrival;
}

struct ShipmentInput {
  string number; /// "" = next of SH-
  string description;
  string direction = "outbound";
  string freightOrderId;
  string locationId;
  string partnerId;
  string partnerName;
  string trackingNumber;
  string plannedDate;
}

struct DeliveryInput {
  string number; /// "" = next of DL-
  string description;
  string direction = "outbound";
  string shipmentId;
  string locationId;
  string partnerId;
  string partnerName;
  string deliveryAddress;
  string plannedDate;
}

struct DeliveryItemInput {
  string deliveryId;
  string itemNumber; /// "" = next of the delivery (000010, 000020, …)
  string productId;
  string productDescription;
  double quantity = 0;
  string unit = "PC";
  double weightKg = 0;
  double volumeM3 = 0;
}

struct WarehouseOrderInput {
  string number; /// "" = next of WO-
  string description;
  string deliveryId;
  string locationId; /// "" = the location of the delivery
  string assignedTo;
  string dueAt;
}

struct WarehouseTaskInput {
  string number; /// "" = next of WT-
  string taskType = "picking";
  string warehouseOrderId;
  string sourceBin;
  string destinationBin;
  string productId;
  string productDescription;
  double quantity = 0;
  string unit = "PC";
  string assignedTo;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
