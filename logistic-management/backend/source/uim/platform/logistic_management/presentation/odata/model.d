/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): master data needs Configure, the
/// documents (freight orders, shipments, deliveries and items, warehouse
/// orders and tasks) Plan; users, roles and the audit log Admin. Status
/// changes are actions (Execute; cancelling Plan; carriers Configure). The
/// status of a document, names of referenced objects, counts and totals are
/// computed. Planned dates are texts (an ISO date or timestamp); actual
/// times are Edm.DateTimeOffset. User passwords are write-only.
module uim.platform.logistic_management.presentation.odata.model;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.logistics";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("tags" + "tagsText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

/// Postal address properties.
private ODataEntitySetDef addressed(ODataEntitySetDef set) {
  return set.property("street", Edm.string_, "Street")
    .property("postalCode", Edm.string_, "Postal Code")
    .property("city", Edm.string_, "City")
    .property("country", Edm.string_, "Country");
}

ODataServiceModel logisticsModel() {
  auto m = new ODataServiceModel(odataNamespace, "LogisticsService", "Logistics Management Service");

  // ── master data ─────────────────────────────────────────────────────────
  audited(addressed(listed(m.entitySet("Carriers", "Carrier")
      .property("id", Edm.string_, "Carrier", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code", false)
      .property("status", Edm.string_, "Status"), "transportModes", "Transport Modes")
      .property("contactEmail", Edm.string_, "E-Mail")
      .property("contactPhone", Edm.string_, "Phone"))
      .property("taxId", Edm.string_, "Tax ID")
      .property("freightOrderCount", Edm.int32, "Freight Orders")
      .property("openFreightOrderCount", Edm.int32, "Open Freight Orders")
      .computed("freightOrderCount", "openFreightOrderCount")
      .immutableProps("status"))
    .writable()
    .titled("Carrier", "Carriers", "name", "code")
    .columns("name", "code", "status", "transportModesText", "city", "country", "openFreightOrderCount")
    .filters("status", "code", "country")
    .scopes(readScope, configureScope);
  audited(addressed(m.entitySet("Locations", "Location")
      .property("id", Edm.string_, "Location", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code", false)
      .property("locationType", Edm.string_, "Location Type")
      .property("status", Edm.string_, "Status"))
      .property("place", Edm.string_, "Place")
      .property("warehouse", Edm.boolean, "Warehouse")
      .property("usageCount", Edm.int32, "Documents")
      .computed("place", "warehouse", "usageCount"))
    .writable()
    .titled("Location", "Locations", "name", "code")
    .columns("name", "code", "locationType", "status", "place", "usageCount")
    .filters("locationType", "status", "code", "country", "warehouse")
    .scopes(readScope, configureScope);

  // ── transportation ──────────────────────────────────────────────────────
  audited(m.entitySet("FreightOrders", "FreightOrder")
      .property("id", Edm.string_, "Freight Order", false)
      .property("number", Edm.string_, "Number")
      .property("description", Edm.string_, "Description")
      .property("originLocationId", Edm.string_, "Origin", false)
      .property("originName", Edm.string_, "Origin Name")
      .property("destinationLocationId", Edm.string_, "Destination", false)
      .property("destinationName", Edm.string_, "Destination Name")
      .property("carrierId", Edm.string_, "Carrier")
      .property("carrierName", Edm.string_, "Carrier Name")
      .property("transportMode", Edm.string_, "Transport Mode")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("weightKg", Edm.double_, "Weight (kg)")
      .property("volumeM3", Edm.double_, "Volume (m³)")
      .property("plannedDeparture", Edm.string_, "Planned Departure")
      .property("plannedArrival", Edm.string_, "Planned Arrival")
      .property("actualDeparture", Edm.dateTimeOffset, "Actual Departure")
      .property("actualArrival", Edm.dateTimeOffset, "Actual Arrival")
      .property("shipmentCount", Edm.int32, "Shipments")
      .computed("originName", "destinationName", "carrierName", "status", "actualDeparture", "actualArrival",
        "shipmentCount")
      .immutableProps("number"))
    .writable()
    .titled("Freight Order", "Freight Orders", "number", "description")
    .columns("number", "status", "originName", "destinationName", "carrierName", "transportMode", "plannedDeparture")
    .filters("status", "carrierId", "transportMode", "originLocationId", "destinationLocationId")
    .scopes(readScope, planScope);
  audited(m.entitySet("Shipments", "Shipment")
      .property("id", Edm.string_, "Shipment", false)
      .property("number", Edm.string_, "Number")
      .property("description", Edm.string_, "Description")
      .property("direction", Edm.string_, "Direction")
      .property("status", Edm.string_, "Status")
      .property("freightOrderId", Edm.string_, "Freight Order")
      .property("freightOrderNumber", Edm.string_, "Freight Order Number")
      .property("locationId", Edm.string_, "Location", false)
      .property("locationName", Edm.string_, "Location Name")
      .property("partnerId", Edm.string_, "Partner")
      .property("partnerName", Edm.string_, "Partner Name")
      .property("trackingNumber", Edm.string_, "Tracking Number")
      .property("plannedDate", Edm.string_, "Planned Date")
      .property("actualDate", Edm.dateTimeOffset, "Actual Date")
      .property("deliveryCount", Edm.int32, "Deliveries")
      .computed("status", "freightOrderNumber", "locationName", "actualDate", "deliveryCount")
      .immutableProps("number"))
    .writable()
    .titled("Shipment", "Shipments", "number", "partnerName")
    .columns("number", "direction", "status", "partnerName", "freightOrderNumber", "trackingNumber", "plannedDate")
    .filters("status", "direction", "freightOrderId", "locationId", "partnerId")
    .scopes(readScope, planScope);

  // ── deliveries ──────────────────────────────────────────────────────────
  audited(m.entitySet("Deliveries", "Delivery")
      .property("id", Edm.string_, "Delivery", false)
      .property("number", Edm.string_, "Number")
      .property("description", Edm.string_, "Description")
      .property("direction", Edm.string_, "Direction")
      .property("status", Edm.string_, "Status")
      .property("shipmentId", Edm.string_, "Shipment")
      .property("shipmentNumber", Edm.string_, "Shipment Number")
      .property("locationId", Edm.string_, "Location", false)
      .property("locationName", Edm.string_, "Location Name")
      .property("partnerId", Edm.string_, "Partner")
      .property("partnerName", Edm.string_, "Partner Name")
      .property("deliveryAddress", Edm.string_, "Delivery Address")
      .property("plannedDate", Edm.string_, "Planned Date")
      .property("actualDate", Edm.dateTimeOffset, "Actual Date")
      .property("itemCount", Edm.int32, "Items")
      .property("totalWeightKg", Edm.double_, "Total Weight (kg)")
      .property("totalVolumeM3", Edm.double_, "Total Volume (m³)")
      .property("warehouseOrderCount", Edm.int32, "Warehouse Orders")
      .property("overdue", Edm.boolean, "Overdue")
      .computed("status", "shipmentNumber", "locationName", "actualDate", "itemCount", "totalWeightKg", "totalVolumeM3",
        "warehouseOrderCount", "overdue")
      .immutableProps("number"))
    .writable()
    .titled("Delivery", "Deliveries", "number", "partnerName")
    .columns("number", "direction", "status", "partnerName", "shipmentNumber", "plannedDate", "itemCount", "overdue")
    .filters("status", "direction", "shipmentId", "locationId", "partnerId", "overdue")
    .scopes(readScope, planScope);
  audited(m.entitySet("DeliveryItems", "DeliveryItem")
      .property("id", Edm.string_, "Item", false)
      .property("deliveryId", Edm.string_, "Delivery", false)
      .property("deliveryNumber", Edm.string_, "Delivery Number")
      .property("deliveryStatus", Edm.string_, "Delivery Status")
      .property("itemNumber", Edm.string_, "Item Number")
      .property("productId", Edm.string_, "Product", false)
      .property("productDescription", Edm.string_, "Product Description")
      .property("quantity", Edm.double_, "Quantity", false)
      .property("unit", Edm.string_, "Unit")
      .property("weightKg", Edm.double_, "Weight (kg)")
      .property("volumeM3", Edm.double_, "Volume (m³)")
      .computed("deliveryNumber", "deliveryStatus")
      .immutableProps("deliveryId"))
    .writable()
    .titled("Delivery Item", "Delivery Items", "productDescription", "itemNumber")
    .columns("deliveryNumber", "itemNumber", "productId", "productDescription", "quantity", "unit", "weightKg")
    .filters("deliveryId", "productId", "unit")
    .scopes(readScope, planScope);

  // ── warehouse ───────────────────────────────────────────────────────────
  audited(m.entitySet("WarehouseOrders", "WarehouseOrder")
      .property("id", Edm.string_, "Warehouse Order", false)
      .property("number", Edm.string_, "Number")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("deliveryId", Edm.string_, "Delivery")
      .property("deliveryNumber", Edm.string_, "Delivery Number")
      .property("locationId", Edm.string_, "Warehouse")
      .property("locationName", Edm.string_, "Warehouse Name")
      .property("assignedTo", Edm.string_, "Assigned To")
      .property("dueAt", Edm.string_, "Due")
      .property("taskCount", Edm.int32, "Tasks")
      .property("openTaskCount", Edm.int32, "Open Tasks")
      .property("progress", Edm.int32, "Progress (%)")
      .computed("status", "deliveryNumber", "locationName", "taskCount", "openTaskCount", "progress")
      .immutableProps("number"))
    .writable()
    .titled("Warehouse Order", "Warehouse Orders", "number", "description")
    .columns("number", "status", "locationName", "deliveryNumber", "assignedTo", "dueAt", "progress")
    .filters("status", "deliveryId", "locationId", "assignedTo")
    .scopes(readScope, planScope);
  audited(m.entitySet("WarehouseTasks", "WarehouseTask")
      .property("id", Edm.string_, "Warehouse Task", false)
      .property("number", Edm.string_, "Number")
      .property("taskType", Edm.string_, "Task Type")
      .property("status", Edm.string_, "Status")
      .property("warehouseOrderId", Edm.string_, "Warehouse Order", false)
      .property("warehouseOrderNumber", Edm.string_, "Warehouse Order Number")
      .property("locationId", Edm.string_, "Warehouse")
      .property("locationName", Edm.string_, "Warehouse Name")
      .property("sourceBin", Edm.string_, "Source Bin")
      .property("destinationBin", Edm.string_, "Destination Bin")
      .property("productId", Edm.string_, "Product", false)
      .property("productDescription", Edm.string_, "Product Description")
      .property("quantity", Edm.double_, "Quantity", false)
      .property("confirmedQuantity", Edm.double_, "Confirmed Quantity")
      .property("difference", Edm.double_, "Difference")
      .property("unit", Edm.string_, "Unit")
      .property("assignedTo", Edm.string_, "Assigned To")
      .property("confirmedAt", Edm.dateTimeOffset, "Confirmed At")
      .computed("status", "warehouseOrderNumber", "locationId", "locationName", "confirmedQuantity", "difference",
        "confirmedAt")
      .immutableProps("number", "warehouseOrderId"))
    .writable()
    .titled("Warehouse Task", "Warehouse Tasks", "number", "productDescription")
    .columns("number", "taskType", "status", "warehouseOrderNumber", "productId", "quantity", "sourceBin",
      "destinationBin", "assignedTo")
    .filters("status", "taskType", "warehouseOrderId", "locationId", "productId", "assignedTo")
    .scopes(readScope, planScope);

  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SetCarrierStatus", "Carrier").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Set Status").requires(configureScope);
  m.action("SetFreightOrderStatus", "FreightOrder").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).parameter("message").labelled("Set Status").requires(executeScope);
  m.action("SetShipmentStatus", "Shipment").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).labelled("Set Status").requires(executeScope);
  m.action("SetDeliveryStatus", "Delivery").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).labelled("Set Status").requires(executeScope);
  m.action("SetWarehouseOrderStatus", "WarehouseOrder").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).labelled("Set Status").requires(planScope);
  m.action("SetWarehouseTaskStatus", "WarehouseTask").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).labelled("Set Status").requires(executeScope);
  m.action("ConfirmWarehouseTask", "WarehouseTask").parameter("id", Edm.string_, false)
    .parameter("quantity", Edm.double_).parameter("destinationBin").labelled("Confirm").requires(executeScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Clean Up").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = [
    "carriers", "locations", "freightOrders", "shipments", "deliveries", "deliveryItems", "warehouseOrders",
    "warehouseTasks"
  ];
enum string[] housekeepingResultNames = ["logEntries", "cancelledDocuments"];

/// "openFreightOrders" → "Open Freight Orders", "confirmedTasksLast24h" → "Confirmed Tasks (24 h)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  if (name.endsWith("Last24h")) {
    name = name[0 .. $ - "Last24h".length];
    suffix = " (24 h)";
  }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = logisticsModel();
  m.validate();
  assert(m.has("FreightOrders") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("DeliveryItems").propertyOf("deliveryId").immutable_ && m.find("Shipments").propertyOf("status").computed);
  assert(m.find("WarehouseTasks").propertyOf("quantity").type == Edm.double_);
  assert(m.findAction("ConfirmWarehouseTask").returnEdmType == "uim.logistics.WarehouseTask");
  assert(statisticLabel("confirmedTasksLast24h") == "Confirmed Tasks (24 h)");
  assert(statisticLabel("openFreightOrders") == "Open Freight Orders");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
