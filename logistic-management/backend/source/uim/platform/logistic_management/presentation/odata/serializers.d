/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.logistic_management.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// ISO 8601 date-time (seconds, UTC) or null for 0.
Json isoTime(long stdTime) {
  auto text = isoTimeText(stdTime);
  return text.length > 0 ? Json(text) : Json(null);
}

Json texts(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

/// Empty text → null (optional values and references).
Json textOrNull(string value) {
  return value.length > 0 ? Json(value) : Json(null);
}

private Json auditRow(E)(const E e) {
  auto j = Json.emptyObject;
  j["id"] = e.id.value;
  j["tenantId"] = e.tenantId.value;
  j["createdAt"] = isoTime(e.createdAt);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

/// Rounded to 3 decimals (weights, volumes, quantities in rows).
double rounded(double value) {
  import std.math : round;

  return round(value * 1000) / 1000;
}

// ── master data ───────────────────────────────────────────────────────────
private void address(E)(ref Json j, const E e) {
  j["street"] = textOrNull(e.street);
  j["postalCode"] = textOrNull(e.postalCode);
  j["city"] = textOrNull(e.city);
  j["country"] = textOrNull(e.country);
}

Json carrierRow(const Carrier c, long freightOrders, long openFreightOrders) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["code"] = c.code;
  j["status"] = cast(string) c.status;
  list(j, "transportModes", c.transportModes);
  j["contactEmail"] = textOrNull(c.contactEmail);
  j["contactPhone"] = textOrNull(c.contactPhone);
  address(j, c);
  j["taxId"] = textOrNull(c.taxId);
  j["freightOrderCount"] = freightOrders;
  j["openFreightOrderCount"] = openFreightOrders;
  return j;
}

Json locationRow(const Location l, long usage) {
  auto j = auditRow(l);
  j["name"] = l.name;
  j["description"] = l.description;
  j["code"] = l.code;
  j["locationType"] = cast(string) l.locationType;
  j["status"] = cast(string) l.status;
  address(j, l);
  j["place"] = l.place;
  j["warehouse"] = l.isWarehouse;
  j["usageCount"] = usage;
  return j;
}

// ── transportation ────────────────────────────────────────────────────────
/// Names of the objects a freight order refers to.
struct FreightOrderNames {
  string origin;
  string destination;
  string carrier;
}

Json freightOrderRow(const FreightOrder f, const FreightOrderNames n, long shipments) {
  auto j = auditRow(f);
  j["number"] = f.number;
  j["description"] = f.description;
  j["originLocationId"] = f.originLocationId.value;
  j["originName"] = textOrNull(n.origin);
  j["destinationLocationId"] = f.destinationLocationId.value;
  j["destinationName"] = textOrNull(n.destination);
  j["carrierId"] = textOrNull(f.carrierId.value);
  j["carrierName"] = textOrNull(n.carrier);
  j["transportMode"] = cast(string) f.transportMode;
  j["status"] = cast(string) f.status;
  j["statusMessage"] = textOrNull(f.statusMessage);
  j["weightKg"] = rounded(f.weightKg);
  j["volumeM3"] = rounded(f.volumeM3);
  j["plannedDeparture"] = textOrNull(validityText(f.plannedDeparture));
  j["plannedArrival"] = textOrNull(validityText(f.plannedArrival));
  j["actualDeparture"] = isoTime(f.actualDeparture);
  j["actualArrival"] = isoTime(f.actualArrival);
  j["shipmentCount"] = shipments;
  return j;
}

Json shipmentRow(const Shipment s, string freightOrderNumber, string locationName, long deliveries) {
  auto j = auditRow(s);
  j["number"] = s.number;
  j["description"] = s.description;
  j["direction"] = cast(string) s.direction;
  j["status"] = cast(string) s.status;
  j["freightOrderId"] = textOrNull(s.freightOrderId.value);
  j["freightOrderNumber"] = textOrNull(freightOrderNumber);
  j["locationId"] = s.locationId.value;
  j["locationName"] = textOrNull(locationName);
  j["partnerId"] = textOrNull(s.partnerId);
  j["partnerName"] = textOrNull(s.partnerName);
  j["trackingNumber"] = textOrNull(s.trackingNumber);
  j["plannedDate"] = textOrNull(validityText(s.plannedDate));
  j["actualDate"] = isoTime(s.actualDate);
  j["deliveryCount"] = deliveries;
  return j;
}

// ── deliveries ────────────────────────────────────────────────────────────
/// Derived facts of a delivery.
struct DeliveryFacts {
  string shipmentNumber;
  string locationName;
  long items;
  double weightKg = 0;
  double volumeM3 = 0;
  long warehouseOrders;
}

Json deliveryRow(const Delivery d, const DeliveryFacts f, long now) {
  auto j = auditRow(d);
  j["number"] = d.number;
  j["description"] = d.description;
  j["direction"] = cast(string) d.direction;
  j["status"] = cast(string) d.status;
  j["shipmentId"] = textOrNull(d.shipmentId.value);
  j["shipmentNumber"] = textOrNull(f.shipmentNumber);
  j["locationId"] = d.locationId.value;
  j["locationName"] = textOrNull(f.locationName);
  j["partnerId"] = textOrNull(d.partnerId);
  j["partnerName"] = textOrNull(d.partnerName);
  j["deliveryAddress"] = textOrNull(d.deliveryAddress);
  j["plannedDate"] = textOrNull(validityText(d.plannedDate));
  j["actualDate"] = isoTime(d.actualDate);
  j["itemCount"] = f.items;
  j["totalWeightKg"] = rounded(f.weightKg);
  j["totalVolumeM3"] = rounded(f.volumeM3);
  j["warehouseOrderCount"] = f.warehouseOrders;
  j["overdue"] = d.isOverdueAt(now);
  return j;
}

Json deliveryItemRow(const DeliveryItem i, string deliveryNumber, string deliveryStatus) {
  auto j = auditRow(i);
  j["deliveryId"] = i.deliveryId.value;
  j["deliveryNumber"] = textOrNull(deliveryNumber);
  j["deliveryStatus"] = textOrNull(deliveryStatus);
  j["itemNumber"] = i.itemNumber;
  j["productId"] = i.productId;
  j["productDescription"] = textOrNull(i.productDescription);
  j["quantity"] = rounded(i.quantity);
  j["unit"] = i.unit;
  j["weightKg"] = rounded(i.weightKg);
  j["volumeM3"] = rounded(i.volumeM3);
  return j;
}

// ── warehouse ─────────────────────────────────────────────────────────────
/// Derived facts of a warehouse order.
struct WarehouseOrderFacts {
  string deliveryNumber;
  string locationName;
  long tasks;
  long openTasks;
  long finishedTasks; /// confirmed or cancelled
}

Json warehouseOrderRow(const WarehouseOrder o, const WarehouseOrderFacts f) {
  auto j = auditRow(o);
  j["number"] = o.number;
  j["description"] = o.description;
  j["status"] = cast(string) o.status;
  j["deliveryId"] = textOrNull(o.deliveryId.value);
  j["deliveryNumber"] = textOrNull(f.deliveryNumber);
  j["locationId"] = o.locationId.value;
  j["locationName"] = textOrNull(f.locationName);
  j["assignedTo"] = textOrNull(o.assignedTo);
  j["dueAt"] = textOrNull(validityText(o.dueAt, true));
  j["taskCount"] = f.tasks;
  j["openTaskCount"] = f.openTasks;
  j["progress"] = f.tasks > 0 ? f.finishedTasks * 100 / f.tasks : 0;
  return j;
}

Json warehouseTaskRow(const WarehouseTask t, string orderNumber, string locationName) {
  auto j = auditRow(t);
  j["number"] = t.number;
  j["taskType"] = cast(string) t.taskType;
  j["status"] = cast(string) t.status;
  j["warehouseOrderId"] = t.warehouseOrderId.value;
  j["warehouseOrderNumber"] = textOrNull(orderNumber);
  j["locationId"] = t.locationId.value;
  j["locationName"] = textOrNull(locationName);
  j["sourceBin"] = textOrNull(t.sourceBin);
  j["destinationBin"] = textOrNull(t.destinationBin);
  j["productId"] = t.productId;
  j["productDescription"] = textOrNull(t.productDescription);
  j["quantity"] = rounded(t.quantity);
  auto confirmed = t.status == WarehouseTaskStatus.confirmed;
  j["confirmedQuantity"] = confirmed ? Json(rounded(t.confirmedQuantity)) : Json(null);
  j["difference"] = confirmed ? Json(rounded(t.confirmedQuantity - t.quantity)) : Json(null);
  j["unit"] = t.unit;
  j["assignedTo"] = textOrNull(t.assignedTo);
  j["confirmedAt"] = isoTime(t.confirmedAt);
  return j;
}

// ── identity and access management ────────────────────────────────────────

Json userRow(const UserAccount u, const string[] scopes, long now) {
  auto j = auditRow(u);
  j["displayName"] = u.displayName;
  j["email"] = u.email;
  j["language"] = u.language;
  j["password"] = Json(null); // write-only
  list(j, "roles", u.roles);
  list(j, "scopes", scopes);
  j["locked"] = u.locked;
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(now);
  j["failedLogins"] = u.failedLogins;
  j["lastLoginAt"] = isoTime(u.lastLoginAt);
  return j;
}

Json roleRow(const Role r, long users) {
  auto j = auditRow(r);
  j["name"] = r.name;
  j["description"] = r.description;
  list(j, "scopes", r.scopes);
  j["builtIn"] = r.builtIn;
  j["userCount"] = users;
  return j;
}

Json logEntryRow(const LogEntry e) {
  auto j = auditRow(e);
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["eventType"] = e.eventType;
  j["subject"] = e.subject;
  j["actor"] = e.createdBy.value;
  j["message"] = e.message;
  j["details"] = e.details;
  return j;
}

Json statisticsRow(const LgmStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!LgmStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

// ── results ───────────────────────────────────────────────────────────────

Json resultRow(R)(const R r) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R)
    j[name] = __traits(getMember, r, name);
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  Carrier c;
  c.transportModes = ["road", "rail"];
  assert(carrierRow(c, 2, 1)["transportModesText"].get!string == "road, rail");
  Delivery d;
  d.plannedDate = validityTime("2026-01-01", "plannedDate");
  DeliveryFacts f;
  f.items = 2;
  f.weightKg = 1.0 / 3;
  auto dr = deliveryRow(d, f, validityTime("2026-02-01", "date"));
  assert(dr["plannedDate"].get!string == "2026-01-01" && dr["overdue"].get!bool && dr["totalWeightKg"].get!double == 0.333);
  assert(dr["shipmentId"].type == Json.Type.null_ && dr["actualDate"].type == Json.Type.null_);
  WarehouseTask t;
  t.quantity = 10;
  assert(warehouseTaskRow(t, "WO-1", "")["confirmedQuantity"].type == Json.Type.null_);
  t.status = WarehouseTaskStatus.confirmed;
  t.confirmedQuantity = 8;
  assert(warehouseTaskRow(t, "WO-1", "")["difference"].get!double == -2);
  WarehouseOrderFacts of;
  of.tasks = 4;
  of.finishedTasks = 1;
  assert(warehouseOrderRow(WarehouseOrder.init, of)["progress"].get!long == 25);
  assert(resultRow(SeedResult(1, 2, 3, 4, 5, 6, 7, 8))["warehouseTasks"].get!long == 8);
}
