/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: master data (carriers,
/// locations), transportation (freight orders, shipments), deliveries with
/// items, the warehouse (orders, tasks) with their status networks, the
/// scopes (Read / Execute / Plan / Configure / Admin), the built-in login, the
/// OData engine with scope enforcement, German messages, housekeeping, demo
/// content and every storage backend (MongoDB only with
/// LOGISTICS_TEST_MONGO_URI).
module logistics_flows;

import std.algorithm : all, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.logistic_management;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private LgmContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new LgmContainer(loadLgmConfig(o, "/nonexistent"), storage, clock !is null ? clock : new ManualClock(nowStdTime()));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private auto system() {
  return Caller.system;
}

/// Master data: warehouse "wdf", distribution center "hh", customer "muc";
/// carriers "dhl" (road, rail) and "ocean" (sea).
private void setUpMasterData(LgmContainer c, Caller caller) {
  c.ports.locations.create(createCommand(t, caller, "wdf", LocationInput("Warehouse Walldorf", "", "wh-wdf",
      "warehouse", "active", "", "69190", "Walldorf", "de")));
  c.ports.locations.create(createCommand(t, caller, "hh", LocationInput("DC Hamburg", "", "DC-HH",
      "distributionCenter", "active", "", "", "Hamburg", "DE")));
  c.ports.locations.create(createCommand(t, caller, "muc", LocationInput("Customer Munich", "", "CUST-MUC", "customer",
      "active", "", "", "München", "DE")));
  CarrierInput dhl;
  dhl.name = "DHL Freight";
  dhl.code = "dhl";
  dhl.transportModes = ["road", "RAIL", "road"];
  c.ports.carriers.create(createCommand(t, caller, "dhl", dhl));
  CarrierInput ocean;
  ocean.name = "Ocean Lines";
  ocean.code = "OCEAN";
  ocean.transportModes = ["sea"];
  c.ports.carriers.create(createCommand(t, caller, "ocean", ocean));
}

private FreightOrder addFreightOrder(LgmContainer c, Caller caller, string id, string carrier = "dhl",
  string mode = "road", string departure = "2026-12-10", string arrival = "2026-12-11") {
  FreightOrderInput i;
  i.originLocationId = "wdf";
  i.destinationLocationId = "muc";
  i.carrierId = carrier;
  i.transportMode = mode;
  i.weightKg = 1200;
  i.plannedDeparture = departure;
  i.plannedArrival = arrival;
  return c.ports.freightOrders.create(createCommand(t, caller, id, i));
}

private Delivery addDelivery(LgmContainer c, Caller caller, string id, string shipment = "", string planned = "",
  int items = 1) {
  DeliveryInput i;
  i.shipmentId = shipment;
  i.locationId = "wdf";
  i.partnerName = "Bavaria Retail";
  i.plannedDate = planned;
  auto d = c.ports.deliveries.create(createCommand(t, caller, id, i));
  foreach (n; 0 .. items)
    c.ports.deliveryItems.create(createCommand(t, caller, "", DeliveryItemInput(id, "", "MAT-" ~ (100 + n).to!string,
        "Product", 2, "pc", 50, 0.5)));
  return d;
}

private WarehouseTask addTask(LgmContainer c, Caller caller, string id, string order, string type = "picking",
  string source = "a-01-01", string destination = "", double quantity = 10) {
  return c.ports.warehouseTasks.create(createCommand(t, caller, id, WarehouseTaskInput("", type, order, source,
      destination, "MAT-100", "Pallet rack", quantity, "", "")));
}

/// Delivery → shipment → freight order → arrival, and a warehouse order on any storage.
private void logisticsFlow(LgmContainer c) {
  auto planner = as("pia", "Plan");
  auto operator = as("otto", "Execute");
  setUpMasterData(c, as("mia", "Configure"));
  auto loc = c.ports.locations.get(t, LocationId("wdf"), system);
  assert(loc.code == "WH-WDF" && loc.country == "DE" && loc.isWarehouse);
  assert(c.ports.carriers.get(t, CarrierId("dhl"), system).transportModes == ["road", "rail"], "normalized modes");

  auto fo = addFreightOrder(c, planner, "fo1");
  assert(fo.number == "FO-000001" && fo.status == FreightOrderStatus.draft);
  auto sh = c.ports.shipments.create(createCommand(t, planner, "sh1", ShipmentInput("", "", "outbound", "fo1", "wdf",
      "C-1", "Bavaria Retail", "JJD1", "2026-12-10")));
  assert(sh.number == "SH-000001");
  auto d = addDelivery(c, planner, "d1", "sh1", "", 2);
  assert(d.number == "DL-000001");
  auto items = c.ports.deliveryItems.list(t, system);
  assert(items.length == 2 && items[0].itemNumber == "000010" && items[1].itemNumber == "000020" && items[0].unit == "PC");

  // warehouse: pick the delivery
  c.ports.warehouseOrders.create(createCommand(t, planner, "wo1", WarehouseOrderInput("", "pick d1", "d1", "",
      "anna", "2026-12-09")));
  auto wo = c.ports.warehouseOrders.get(t, WarehouseOrderId("wo1"), system);
  assert(wo.locationId == LocationId("wdf"), "the warehouse of the delivery");
  addTask(c, planner, "t1", "wo1");
  addTask(c, planner, "t2", "wo1", "picking", "B-02-02", "", 4);
  assert(c.ports.warehouseTasks.get(t, WarehouseTaskId("t1"), system).assignedTo == "anna", "assigned like the order");
  c.ports.warehouseOrders.setStatus(t, WarehouseOrderId("wo1"), "released", planner);
  assert(c.ports.warehouseTasks.get(t, WarehouseTaskId("t2"), system).status == WarehouseTaskStatus.queued);
  c.ports.deliveries.setStatus(t, DeliveryId("d1"), "picking", operator);
  c.ports.warehouseTasks.setStatus(t, WarehouseTaskId("t1"), "inProgress", operator);
  assert(c.ports.warehouseOrders.get(t, WarehouseOrderId("wo1"), system).status == WarehouseOrderStatus.inProgress);
  ConfirmTaskRequest confirm;
  confirm.tenantId = t;
  confirm.caller = operator;
  confirm.id = "t1";
  confirm.quantity = 9;
  auto t1 = c.ports.warehouseTasks.confirm(confirm);
  assert(t1.status == WarehouseTaskStatus.confirmed && t1.confirmedQuantity == 9 && t1.confirmedAt > 0);
  confirm.id = "t2";
  confirm.quantity = double.nan; // the planned quantity
  auto t2 = c.ports.warehouseTasks.confirm(confirm);
  assert(t2.status == WarehouseTaskStatus.confirmed && t2.confirmedQuantity == 4, "a queued task is confirmed in one step");
  assert(c.ports.warehouseOrders.get(t, WarehouseOrderId("wo1"), system).status == WarehouseOrderStatus.completed,
    "completed with its last task");
  c.ports.deliveries.setStatus(t, DeliveryId("d1"), "packed", operator);

  // transportation
  c.ports.freightOrders.setStatus(t, FreightOrderId("fo1"), "planned", "Carrier confirmed", planner);
  c.ports.shipments.setStatus(t, ShipmentId("sh1"), "inProgress", operator);
  c.ports.shipments.setStatus(t, ShipmentId("sh1"), "shipped", operator);
  assert(c.ports.deliveries.get(t, DeliveryId("d1"), system).status == DeliveryStatus.shipped, "ships with its shipment");
  c.ports.freightOrders.setStatus(t, FreightOrderId("fo1"), "inTransit", "", operator);
  auto arrived = c.ports.freightOrders.setStatus(t, FreightOrderId("fo1"), "delivered", "Arrived", operator);
  assert(arrived.actualDeparture > 0 && arrived.actualArrival >= arrived.actualDeparture);
  assert(arrived.statusMessage == "Arrived");
  assert(c.ports.shipments.get(t, ShipmentId("sh1"), system).status == ShipmentStatus.delivered);
  auto delivered = c.ports.deliveries.get(t, DeliveryId("d1"), system);
  assert(delivered.status == DeliveryStatus.delivered && delivered.actualDate > 0);

  auto s = c.ports.statistics.compute(t);
  assert(s.carriers == 2 && s.locations == 3 && s.warehouses == 2 && s.freightOrders == 1, statisticsRow(s).toString);
  assert(s.openFreightOrders == 0 && s.openDeliveries == 0 && s.openWarehouseTasks == 0, statisticsRow(s).toString);
  assert(s.confirmedTasksLast24h == 2 && s.logEntriesLast24h > 0 && s.warningsLast24h > 0, statisticsRow(s).toString);
}

unittest {
  logisticsFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-lgm-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  logisticsFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  logisticsFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  auto task = other.ports.warehouseTasks.get(t, WarehouseTaskId("t1"), system);
  assert(task.confirmedQuantity == 9 && task.sourceBin == "A-01-01" && task.status == WarehouseTaskStatus.confirmed);
  assert(other.ports.freightOrders.get(t, FreightOrderId("fo1"), system).weightKg == 1200);

  auto mongoUri = () @trusted { return environment.get("LOGISTICS_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_logistics_test_" ~ randomUUID.toString[0 .. 8];
    logisticsFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Master data rules: codes, transport modes, carrier status and references.
unittest {
  auto c = newContainer();
  setUpMasterData(c, system);
  CarrierInput dup;
  dup.name = "Other";
  dup.code = "DHL";
  dup.transportModes = ["air"];
  assert(failsWith(LgmErrorKind.conflict, () { c.ports.carriers.create(createCommand(t, system, "", dup)); }));
  dup.code = "AIR";
  dup.transportModes = [];
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.carriers.create(createCommand(t, system, "", dup)); }));
  dup.transportModes = ["hyperloop"];
  assert(failsWith(LgmErrorKind.invalid, () { c.ports.carriers.create(createCommand(t, system, "", dup)); }));
  assert(failsWith(LgmErrorKind.invalid, () {
      c.ports.locations.create(createCommand(t, system, "x", LocationInput("X", "", "X1", "moon")));
    }));

  // a suspended carrier takes no freight orders; a sea carrier no road orders
  c.ports.carriers.setStatus(t, CarrierId("ocean"), "suspended", system);
  assert(failsWith(LgmErrorKind.ruleViolation, () { addFreightOrder(c, system, "f-sea", "ocean", "sea"); }));
  c.ports.carriers.setStatus(t, CarrierId("ocean"), "active", system);
  addFreightOrder(c, system, "f-sea", "ocean", "road");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f-sea"), "planned", "", system);
    }), "ocean does not offer road");

  // a planned order keeps its carrier's mode
  addFreightOrder(c, system, "f1");
  c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "planned", "", system);
  CarrierInput modes;
  modes.transportModes = ["rail"];
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.carriers.update(updateCommand(t, system, "dhl", modes, "transportModes"));
    }));
  // references block deletion
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.carriers.remove(t, CarrierId("dhl"), system); }));
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.locations.remove(t, LocationId("wdf"), system); }));
  c.ports.locations.remove(t, LocationId("hh"), system);
  // an inactive location takes no new documents
  LocationInput inactive;
  inactive.status = "inactive";
  c.ports.locations.update(updateCommand(t, system, "muc", inactive, "status"));
  assert(failsWith(LgmErrorKind.ruleViolation, () { addFreightOrder(c, system, "f2"); }));
  // status of a carrier only by its action (immutable on update)
  CarrierInput status;
  status.status = "inactive";
  assert(failsWith(LgmErrorKind.invalid, () {
      c.ports.carriers.update(updateCommand(t, system, "dhl", status, "status"));
    }));
}

/// Document rules: numbers, status networks, changeability, deletion and the follow-ups.
unittest {
  auto c = newContainer();
  setUpMasterData(c, system);

  // numbers: given (upper case) or the next of the range; unique
  FreightOrderInput i;
  i.number = "fo-777";
  i.originLocationId = "wdf";
  i.destinationLocationId = "muc";
  assert(c.ports.freightOrders.create(createCommand(t, system, "f0", i)).number == "FO-777");
  assert(failsWith(LgmErrorKind.conflict, () { c.ports.freightOrders.create(createCommand(t, system, "f00", i)); }));
  i.number = "";
  i.destinationLocationId = "wdf";
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.freightOrders.create(createCommand(t, system, "", i)); }));
  i.destinationLocationId = "muc";
  i.plannedDeparture = "2026-12-10";
  i.plannedArrival = "2026-12-09";
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.freightOrders.create(createCommand(t, system, "", i)); }));
  assert(failsWith(LgmErrorKind.invalid, () {
      FreightOrderInput n;
      n.number = "FO-1";
      c.ports.freightOrders.update(updateCommand(t, system, "f0", n, "number"));
    }), "numbers are immutable");

  // planning needs a carrier and the dates
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f0"), "planned", "", system);
    }));
  addFreightOrder(c, system, "f1", "dhl", "road", "", "");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "planned", "", system);
    }));
  addFreightOrder(c, system, "f2");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f2"), "delivered", "", system);
    }), "not along the network");
  c.ports.freightOrders.setStatus(t, FreightOrderId("f2"), "planned", "", system);
  c.ports.freightOrders.setStatus(t, FreightOrderId("f2"), "inTransit", "", system);
  FreightOrderInput desc;
  desc.description = "late change";
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.freightOrders.update(updateCommand(t, system, "f2", desc, "description"));
    }), "in transit");
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.freightOrders.remove(t, FreightOrderId("f2"), system); }));
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.shipments.create(createCommand(t, system, "", ShipmentInput("", "", "outbound", "f2", "wdf")));
    }), "a freight order in transit takes no shipments");

  // shipments ship packed deliveries only; cancelling releases them
  c.ports.shipments.create(createCommand(t, system, "s1", ShipmentInput("", "", "outbound", "f1", "wdf")));
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.shipments.setStatus(t, ShipmentId("s1"), "inProgress", system);
      c.ports.shipments.setStatus(t, ShipmentId("s1"), "shipped", system);
    }), "no deliveries");
  addDelivery(c, system, "d1", "s1");
  addDelivery(c, system, "d2", "s1", "", 0);
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.deliveries.setStatus(t, DeliveryId("d2"), "picking", system);
    }), "no items");
  c.ports.deliveries.setStatus(t, DeliveryId("d1"), "picking", system);
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.deliveryItems.create(createCommand(t, system, "", DeliveryItemInput("d1", "", "MAT-9", "", 1)));
    }), "items are locked after picking started");
  assert(failsWith(LgmErrorKind.invalid, () {
      c.ports.deliveryItems.create(createCommand(t, system, "", DeliveryItemInput("d2", "", "MAT-9", "", 0)));
    }), "quantity must be positive");
  c.ports.deliveries.setStatus(t, DeliveryId("d1"), "packed", system);
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.shipments.setStatus(t, ShipmentId("s1"), "shipped", system);
    }), "d2 is not packed");
  c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "cancelled", "", system);
  assert(c.ports.shipments.get(t, ShipmentId("s1"), system).freightOrderId.isNull, "released by the cancellation");
  c.ports.shipments.setStatus(t, ShipmentId("s1"), "cancelled", system);
  assert(c.ports.deliveries.get(t, DeliveryId("d1"), system).shipmentId.isNull);
  c.ports.freightOrders.remove(t, FreightOrderId("f1"), system);
  c.ports.deliveries.remove(t, DeliveryId("d2"), system);

  // the warehouse: release needs tasks; tasks need bins; created orders cannot start
  c.ports.warehouseOrders.create(createCommand(t, system, "w1", WarehouseOrderInput("", "", "", "wdf")));
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.warehouseOrders.setStatus(t, WarehouseOrderId("w1"), "released", system);
    }));
  assert(failsWith(LgmErrorKind.ruleViolation, () { addTask(c, system, "x", "w1", "picking", ""); }));
  assert(failsWith(LgmErrorKind.ruleViolation, () { addTask(c, system, "x", "w1", "transfer", "A-1", "A-1"); }));
  assert(failsWith(LgmErrorKind.invalid, () { addTask(c, system, "x", "w1", "picking", "a 1"); }));
  addTask(c, system, "k1", "w1", "putaway", "", "C-03-01", 3);
  addTask(c, system, "k2", "w1", "counting", "D-01");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.warehouseTasks.setStatus(t, WarehouseTaskId("k1"), "inProgress", system);
    }), "order not released");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.warehouseOrders.create(createCommand(t, system, "", WarehouseOrderInput("", "", "", "muc")));
    }), "a customer is no warehouse");
  c.ports.warehouseOrders.setStatus(t, WarehouseOrderId("w1"), "released", system);
  c.ports.warehouseTasks.setStatus(t, WarehouseTaskId("k1"), "inProgress", system);
  WarehouseTaskInput qty;
  qty.quantity = 5;
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.warehouseTasks.update(updateCommand(t, system, "k1", qty, "quantity"));
    }), "started tasks are locked");
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.warehouseOrders.setStatus(t, WarehouseOrderId("w1"), "completed", system);
    }), "open tasks");
  c.ports.warehouseOrders.setStatus(t, WarehouseOrderId("w1"), "cancelled", system);
  assert(c.ports.warehouseTasks.list(t, system).all!(x => x.status == WarehouseTaskStatus.cancelled));
  assert(failsWith(LgmErrorKind.ruleViolation, () { addTask(c, system, "k3", "w1", "counting", "D-01"); }));
  c.ports.warehouseOrders.remove(t, WarehouseOrderId("w1"), system);
  assert(c.ports.warehouseTasks.list(t, system).length == 0, "deleted with their order");

  // a delivery with an open warehouse order cannot be cancelled
  c.ports.warehouseOrders.create(createCommand(t, system, "w2", WarehouseOrderInput("", "", "d1")));
  assert(failsWith(LgmErrorKind.ruleViolation, () {
      c.ports.deliveries.setStatus(t, DeliveryId("d1"), "cancelled", system);
    }));
  assert(failsWith(LgmErrorKind.notFound, () { c.ports.deliveries.get(t, DeliveryId("nope"), system); }));
}

/// Scopes: Read reads, Execute changes statuses, Plan plans documents, Configure master data, Admin users and logs.
unittest {
  auto c = newContainer();
  setUpMasterData(c, system);
  auto viewer = as("vic", "Read");
  auto operator = as("otto", "Execute");
  auto planner = as("pia", "Plan");
  assert(c.ports.carriers.list(t, viewer).length == 2);
  assert(failsWith(LgmErrorKind.forbidden, () { addFreightOrder(c, viewer, "f0"); }));
  assert(failsWith(LgmErrorKind.forbidden, () { addFreightOrder(c, operator, "f0"); }));
  addFreightOrder(c, planner, "f1");
  assert(failsWith(LgmErrorKind.forbidden, () {
      c.ports.carriers.setStatus(t, CarrierId("dhl"), "inactive", planner);
    }), "master data needs Configure");
  c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "planned", "", operator);
  assert(failsWith(LgmErrorKind.forbidden, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "cancelled", "", operator);
    }), "cancelling is planning");
  assert(failsWith(LgmErrorKind.forbidden, () {
      c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "inTransit", "", viewer);
    }));
  c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "inTransit", "", as("mia", "Configure"));
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "pia";
  r.password = "planner password";
  r.roles = ["TransportPlanner"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(LgmErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "pia";
  login.password = "planner password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Execute", "Plan"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "pia" && ctx.hasScope("Plan"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(LgmErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "planner password";
  assert(failsWith(LgmErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("pia"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("pia");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(LgmErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("WarehouseOperator"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpMasterData(c, Caller.system);
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto order = Json(["originLocationId": Json("wdf"), "destinationLocationId": Json("muc"), "carrierId": Json("dhl"),
      "weightKg": Json("1250.5"), "plannedDeparture": Json("2026-12-10"), "plannedArrival": Json("2026-12-11T08:00:00Z"),
      "status": Json("delivered")]);
  assert(status(() { c.engine.create(viewer, "FreightOrders", order); }) == 403);
  RequestContext planner = viewer;
  planner.userId = "pia";
  planner.scopes = ["Read", "Execute", "Plan"];
  auto row = c.engine.create(planner, "FreightOrders", order);
  assert(row["status"].get!string == "draft", "status is computed");
  assert(row["number"].get!string == "FO-000001" && row["carrierName"].get!string == "DHL Freight");
  assert(row["originName"].get!string == "Warehouse Walldorf" && row["weightKg"].get!double == 1250.5);
  assert(row["plannedArrival"].get!string == "2026-12-11T08:00:00Z" && row["plannedDeparture"].get!string == "2026-12-10");
  auto id = row["id"].get!string;
  assert(status(() { c.engine.create(planner, "Carriers", Json(["name": Json("X"), "code": Json("X"),
        "transportModes": Json([Json("road")])])); }) == 403);
  assert(status(() { c.engine.query(planner, "Users", null); }) == 403);
  // immutable properties are ignored on PATCH (OData engine), the rest applies
  auto patched = c.engine.update(planner, "FreightOrders", id, Json(["number": Json("X-1"), "volumeM3": Json(7)]));
  assert(patched["number"].get!string == "FO-000001" && patched["volumeM3"].get!double == 7);

  // status actions: Execute moves, Read does not
  auto params = Json(["id": Json(id), "status": Json("planned"), "message": Json("Booked")]);
  assert(status(() { c.engine.invoke(viewer, "SetFreightOrderStatus", params); }) == 403);
  auto planned = c.engine.invoke(planner, "SetFreightOrderStatus", params);
  assert(planned["status"].get!string == "planned" && planned["statusMessage"].get!string == "Booked");
  auto dl = c.engine.create(planner, "Deliveries", Json(["locationId": Json("wdf"), "plannedDate": Json("2020-01-01")]));
  c.engine.create(planner, "DeliveryItems", Json(["deliveryId": dl["id"], "productId": Json("MAT-1"),
      "quantity": Json(3), "weightKg": Json(1.5)]));
  c.engine.create(planner, "DeliveryItems", Json(["deliveryId": dl["id"], "productId": Json("MAT-2"),
      "quantity": Json(1), "weightKg": Json(2)]));
  auto dlRow = c.engine.read(viewer, "Deliveries", dl["id"].get!string);
  assert(dlRow["itemCount"].get!long == 2 && dlRow["totalWeightKg"].get!double == 3.5 && dlRow["overdue"].get!bool);
  assert(c.engine.query(viewer, "Deliveries", ["$filter": "overdue eq true"]).total == 1);
  auto wo = c.engine.create(planner, "WarehouseOrders", Json(["deliveryId": dl["id"]]));
  auto task = c.engine.create(planner, "WarehouseTasks", Json(["warehouseOrderId": wo["id"], "taskType": Json("picking"),
      "sourceBin": Json("A-1"), "productId": Json("MAT-1"), "quantity": Json(3)]));
  c.engine.invoke(planner, "SetWarehouseOrderStatus", Json(["id": wo["id"], "status": Json("released")]));
  c.engine.invoke(planner, "SetWarehouseTaskStatus", Json(["id": task["id"], "status": Json("inProgress")]));
  auto confirmed = c.engine.invoke(planner, "ConfirmWarehouseTask", Json(["id": task["id"], "quantity": Json(2)]));
  assert(confirmed["status"].get!string == "confirmed" && confirmed["difference"].get!double == -1);
  auto woRow = c.engine.read(viewer, "WarehouseOrders", wo["id"].get!string);
  assert(woRow["status"].get!string == "completed" && woRow["progress"].get!long == 100);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["openFreightOrders"].get!long == 1 && stats["confirmedTasksLast24h"].get!long == 1);
  assert(c.audit.types.canFind("warehouseTask.difference") && c.audit.types.canFind("warehouseOrder.completed"));

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "FreightOrders", order);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Plan'", e.msg);
  try {
    c.engine.read(viewer, "Shipments", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Sendung 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.invoke(planner, "SetFreightOrderStatus", Json(["id": Json(id), "status": Json("delivered")]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg.startsWith("Frachtauftrag '" ~ id ~ "' kann nicht von 'planned'"), e.msg);
}

/// Housekeeping: log retention and documents cancelled long ago.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpMasterData(c, system);
  addFreightOrder(c, system, "f1");
  c.ports.freightOrders.setStatus(t, FreightOrderId("f1"), "cancelled", "", system);
  addDelivery(c, system, "d1");
  c.ports.deliveries.setStatus(t, DeliveryId("d1"), "cancelled", system);
  addDelivery(c, system, "d2");

  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.cancelledDocuments == 0 && r.logEntries == 0, resultRow(r).toString);
  clock.advance(100 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.cancelledDocuments == 2 && r.logEntries > 0, resultRow(r).toString);
  assert(c.ports.deliveries.list(t, system).length == 1 && c.ports.deliveryItems.list(t, system).length == 1);
  assert(c.ports.freightOrders.list(t, system).length == 0);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.carriers == 4 && r.locations == 5 && r.freightOrders == 3 && r.shipments == 2, resultRow(r).toString);
  assert(r.deliveries == 4 && r.deliveryItems == 6 && r.warehouseOrders == 2 && r.warehouseTasks == 3);
  assert(failsWith(LgmErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  with (c.ports) {
    assert(freightOrders.get(t, FreightOrderId("fo-muc"), system).status == FreightOrderStatus.inTransit);
    assert(freightOrders.get(t, FreightOrderId("fo-lyon"), system).status == FreightOrderStatus.planned);
    assert(shipments.get(t, ShipmentId("sh-muc"), system).status == ShipmentStatus.shipped);
    assert(deliveries.get(t, DeliveryId("dl-muc-2"), system).status == DeliveryStatus.shipped);
    assert(deliveries.get(t, DeliveryId("dl-rhein"), system).status == DeliveryStatus.picking);
    assert(warehouseOrders.get(t, WarehouseOrderId("wo-rhein"), system).status == WarehouseOrderStatus.inProgress);
    assert(warehouseTasks.get(t, WarehouseTaskId("wt-rhein-2"), system).status == WarehouseTaskStatus.queued);
  }
  auto s = c.ports.statistics.compute(t);
  assert(s.activeCarriers == 3 && s.warehouses == 2 && s.freightOrdersInTransit == 1, statisticsRow(s).toString);
  assert(s.overdueDeliveries == 1 && s.openWarehouseTasks == 2 && s.confirmedTasksLast24h == 1, statisticsRow(s).toString);
  auto caps = capabilitiesJson("memory", "jwt", LgmPolicy.init);
  assert(caps["transportModes"].length == 5 && caps["builtInRoles"].length == 5);
}
