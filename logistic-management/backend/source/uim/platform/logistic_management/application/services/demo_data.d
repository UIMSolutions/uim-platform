/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: a small logistics network (a warehouse
/// in Walldorf, a distribution center and the port in Hamburg, a customer
/// and a supplier), four carriers (one suspended), three freight orders
/// (in transit, planned, draft), two shipments, four deliveries with items in
/// different stages and two warehouse orders with picking and put-away
/// tasks — created through the driving ports, so every business rule and
/// status change applies.
module uim.platform.logistic_management.application.services.demo_data;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(LgmPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.carriers.list(t, system).length > 0 || ports.locations.list(t, system).length > 0)
    throw LgmException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto today = nowStdTime();
  string day(long offset) {
    return isoDateText(plusDays(today, offset));
  }

  // ── master data ─────────────────────────────────────────────────────────
  void location(string id, string name, string code, string type, string street, string postalCode, string city,
    string country) {
    ports.locations.create(createCommand(t, system, id, LocationInput(name, "", code, type, "active", street,
        postalCode, city, country)));
    r.locations++;
  }

  location("wh-wdf", "Warehouse Walldorf", "WH-WDF", "warehouse", "Dietmar-Hopp-Allee 16", "69190", "Walldorf", "DE");
  location("dc-hh", "Distribution Center Hamburg", "DC-HH", "distributionCenter", "Am Moldauhafen 1", "20457",
    "Hamburg", "DE");
  location("port-hh", "Port of Hamburg", "PORT-HH", "port", "Bei St. Annen 1", "20457", "Hamburg", "DE");
  location("cust-muc", "Bavaria Retail GmbH", "CUST-MUC", "customer", "Leopoldstraße 10", "80802", "München", "DE");
  location("sup-lyon", "Aciers de Lyon SA", "SUP-LYS", "supplier", "Rue de la Part-Dieu 5", "69003", "Lyon", "FR");

  void carrier(string id, string name, string code, string[] modes, string email, string phone, string city,
    string country, string status = "active") {
    CarrierInput i;
    i.name = name;
    i.code = code;
    i.status = status;
    i.transportModes = modes;
    i.contactEmail = email;
    i.contactPhone = phone;
    i.city = city;
    i.country = country;
    ports.carriers.create(createCommand(t, system, id, i));
    r.carriers++;
  }

  carrier("dhl", "DHL Freight", "DHL", ["road", "rail"], "freight@dhl.example", "+49 228 1820", "Bonn", "DE");
  carrier("db-cargo", "DB Cargo", "DBC", ["rail"], "sales@dbcargo.example", "+49 6131 150", "Mainz", "DE");
  carrier("maersk", "Maersk Line", "MAERSK", ["sea"], "booking@maersk.example", "+45 3363 3363", "Copenhagen", "DK");
  carrier("skyfreight", "Sky Freight Express", "SKYFX", ["air", "road"], "ops@skyfreight.example", "", "Frankfurt",
    "DE", "suspended");

  // ── transportation ──────────────────────────────────────────────────────
  void freightOrder(string id, string description, string origin, string destination, string carrier, string mode,
    double weightKg, double volumeM3, long departure, long arrival) {
    FreightOrderInput i;
    i.description = description;
    i.originLocationId = origin;
    i.destinationLocationId = destination;
    i.carrierId = carrier;
    i.transportMode = mode;
    i.weightKg = weightKg;
    i.volumeM3 = volumeM3;
    i.plannedDeparture = departure == long.min ? "" : day(departure);
    i.plannedArrival = arrival == long.min ? "" : day(arrival);
    ports.freightOrders.create(createCommand(t, system, id, i));
    r.freightOrders++;
  }

  freightOrder("fo-muc", "Retail replenishment Munich", "wh-wdf", "cust-muc", "dhl", "road", 1170, 9.5, 0, 1);
  freightOrder("fo-lyon", "Steel coils from Lyon", "sup-lyon", "wh-wdf", "db-cargo", "rail", 6000, 12, 2, 5);
  freightOrder("fo-hh", "Stock transfer to Hamburg", "wh-wdf", "dc-hh", "", "road", 0, 0, long.min, long.min);

  void shipment(string id, string description, string direction, string freightOrder, string partnerId,
    string partnerName, string tracking, long planned) {
    ports.shipments.create(createCommand(t, system, id, ShipmentInput("", description, direction, freightOrder,
        "wh-wdf", partnerId, partnerName, tracking, day(planned))));
    r.shipments++;
  }

  shipment("sh-muc", "Outbound to Bavaria Retail", "outbound", "fo-muc", "C-1000", "Bavaria Retail GmbH",
    "JJD000390007712345", 0);
  shipment("sh-lyon", "Inbound steel coils", "inbound", "fo-lyon", "S-2000", "Aciers de Lyon SA", "", 5);

  // ── deliveries ──────────────────────────────────────────────────────────
  void delivery(string id, string description, string direction, string shipment, string partnerId,
    string partnerName, string address, long planned) {
    ports.deliveries.create(createCommand(t, system, id, DeliveryInput("", description, direction, shipment, "wh-wdf",
        partnerId, partnerName, address, day(planned))));
    r.deliveries++;
  }

  void item(string delivery, string product, string description, double quantity, string unit, double weightKg,
    double volumeM3) {
    ports.deliveryItems.create(createCommand(t, system, "", DeliveryItemInput(delivery, "", product, description,
        quantity, unit, weightKg, volumeM3)));
    r.deliveryItems++;
  }

  delivery("dl-muc-1", "Racks for store 17", "outbound", "sh-muc", "C-1000", "Bavaria Retail GmbH",
    "Leopoldstraße 10, 80802 München", 0);
  item("dl-muc-1", "MAT-100", "Pallet rack 2.5 m", 10, "PC", 250, 4);
  item("dl-muc-1", "MAT-200", "Shelf boards", 40, "PC", 120, 1.5);
  delivery("dl-muc-2", "Forklift batteries", "outbound", "sh-muc", "C-1000", "Bavaria Retail GmbH",
    "Leopoldstraße 10, 80802 München", 0);
  item("dl-muc-2", "MAT-300", "Forklift battery 48 V", 2, "PC", 800, 4);
  delivery("dl-rhein", "Spare racks Rhein Logistik", "outbound", "", "C-3000", "Rhein Logistik AG",
    "Hafenstraße 3, 68159 Mannheim", -1);
  item("dl-rhein", "MAT-100", "Pallet rack 2.5 m", 10, "PC", 250, 4);
  item("dl-rhein", "MAT-200", "Shelf boards", 4, "PC", 12, 0.2);
  delivery("dl-lyon", "Steel coils", "inbound", "sh-lyon", "S-2000", "Aciers de Lyon SA", "", 5);
  item("dl-lyon", "RAW-10", "Steel coil 1.5 mm", 3, "PC", 6000, 12);

  // ── warehouse ───────────────────────────────────────────────────────────
  void order(string id, string description, string delivery, string assignedTo, long due) {
    ports.warehouseOrders.create(createCommand(t, system, id, WarehouseOrderInput("", description, delivery, "",
        assignedTo, day(due))));
    r.warehouseOrders++;
  }

  void task(string id, string order, string type, string source, string destination, string product,
    string description, double quantity) {
    ports.warehouseTasks.create(createCommand(t, system, id, WarehouseTaskInput("", type, order, source, destination,
        product, description, quantity, "PC", "")));
    r.warehouseTasks++;
  }

  order("wo-rhein", "Picking Rhein Logistik", "dl-rhein", "picker.anna", 0);
  task("wt-rhein-1", "wo-rhein", "picking", "A-01-01", "GI-ZONE", "MAT-100", "Pallet rack 2.5 m", 10);
  task("wt-rhein-2", "wo-rhein", "picking", "B-02-03", "GI-ZONE", "MAT-200", "Shelf boards", 4);
  order("wo-lyon", "Put-away steel coils", "dl-lyon", "forklift.07", 6);
  task("wt-lyon-1", "wo-lyon", "putaway", "GR-ZONE", "C-03-01", "RAW-10", "Steel coil 1.5 mm", 3);

  // ── status changes along the processes ──────────────────────────────────
  foreach (d; ["dl-muc-1", "dl-muc-2"])
    foreach (s; ["picking", "packed"])
      ports.deliveries.setStatus(t, DeliveryId(d), s, system);
  ports.deliveries.setStatus(t, DeliveryId("dl-rhein"), "picking", system);
  ports.freightOrders.setStatus(t, FreightOrderId("fo-muc"), "planned", "Carrier confirmed", system);
  ports.freightOrders.setStatus(t, FreightOrderId("fo-lyon"), "planned", "Booked on train 47110", system);
  ports.shipments.setStatus(t, ShipmentId("sh-muc"), "inProgress", system);
  ports.shipments.setStatus(t, ShipmentId("sh-muc"), "shipped", system);
  ports.freightOrders.setStatus(t, FreightOrderId("fo-muc"), "inTransit", "Departed Walldorf", system);
  ports.warehouseOrders.setStatus(t, WarehouseOrderId("wo-rhein"), "released", system);
  ports.warehouseTasks.setStatus(t, WarehouseTaskId("wt-rhein-1"), "inProgress", system);
  ConfirmTaskRequest confirm;
  confirm.tenantId = t;
  confirm.caller = system;
  confirm.id = "wt-rhein-1";
  ports.warehouseTasks.confirm(confirm);
  return r;
}
