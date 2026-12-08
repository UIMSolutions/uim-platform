/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.logistic_management.presentation.cli.commands;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-logistics-cli";

CliApplication buildLgmCli(LgmContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Logistics management: carriers, locations, freight orders, shipments, deliveries, warehouse orders and tasks, users, roles and the audit log",
    output);
  app.defaultTenant = config.defaultTenant;
  app.defaultUser = "cli";
  app.globalOption("tenant", "<id>", "tenant to operate on (default: " ~ app.defaultTenant ~ ")");
  app.globalOption("user", "<id>", "user recorded as actor (default: cli)");
  app.globalOption("lang", "en|de", "language of the messages (default: " ~ config.defaultLanguage ~ ")");
  app.globalOption("storage", "memory|file|sqlite|mongodb", "storage backend (default: " ~ config.storage.kind ~ ")");
  app.globalOption("data-file", "<path>", "JSON snapshot shared with server and GUI (implies --storage=file)");
  app.globalOption("database-file", "<path>", "SQLite database shared with server and GUI (implies --storage=sqlite)");
  app.globalOption("mongo-uri", "<uri>", "MongoDB connection (implies --storage=mongodb)");
  app.globalOption("config-dir", "<dir>", "directory with default.json (default: config)");
  registerEntityCommands(app, engine);

  int show(CliContext c, Json row) {
    return c.emit(row, TextTable.keyValue(row, row.get!(Json[string]).keys.sort.array));
  }

  int listOf(CliContext c, string set, string[string] options, string[] columns) {
    auto page = engine.query(c.request, set, options);
    return c.emit(Json(page.rows), TextTable.fromRows(page.rows, columns));
  }

  string eq(string attribute, string value) {
    return attribute ~ " eq '" ~ value.replace("'", "''") ~ "'";
  }

  Json invoke(CliContext c, string action, Json parameters) {
    return translated!Json(() => engine.invoke(c.request, action, parameters));
  }

  /// Filters of the --status / --order / --delivery / … options.
  enum string[string] filterAttributes = [
      "order": "warehouseOrderId", "delivery": "deliveryId", "shipment": "shipmentId",
      "freight-order": "freightOrderId", "carrier": "carrierId", "location": "locationId", "type": "taskType"
    ];
  string[string] filtered(CliContext c, string[string] options, string[] names...) {
    string[] filters;
    foreach (n; names)
      if (c.args.has(n))
        filters ~= eq(filterAttributes.get(n, n), c.args.opt(n));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return options;
  }

  /// "<command> <id> <status>" → the status action of a document.
  void statusCommand(string command, string term, string action, string statuses) {
    app.command(command, "<" ~ term ~ "> <" ~ statuses ~ ">" ~ (action == "SetFreightOrderStatus" ? " [--message=<text>]" : ""),
      "Set the status of a " ~ term, (CliContext c) {
      auto p = Json(["id": Json(c.operand(0, term)), "status": Json(c.operand(1, "status"))]);
      if (c.args.has("message"))
        p["message"] = c.args.opt("message");
      auto r = invoke(c, action, p);
      auto label = "number" in r && r["number"].type == Json.Type.string ? r["number"].get!string : r["id"].get!string;
      return c.done(r, format("%s '%s' is %s", term, label, r["status"].get!string));
    }, action == "SetFreightOrderStatus" ? ["message"] : []);
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);

  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d carriers, %d locations, %d freight orders, %d shipments, %d deliveries (%d items), %d warehouse orders (%d tasks)",
      c.request.tenantId, r["carriers"].get!long, r["locations"].get!long, r["freightOrders"].get!long,
      r["shipments"].get!long, r["deliveries"].get!long, r["deliveryItems"].get!long, r["warehouseOrders"].get!long,
      r["warehouseTasks"].get!long));
  }, []);

  // ── master data ─────────────────────────────────────────────────────────
  app.command("carriers", "[--status=<status>]", "List the carriers", (CliContext c) =>
    listOf(c, "Carriers", filtered(c, ["$orderby": "name"], "status"), [
      "id", "code", "name", "status", "transportModesText", "city", "country", "openFreightOrderCount"
    ]), ["status"]);
  statusCommand("carrier-status", "carrier", "SetCarrierStatus", "active|inactive|suspended");
  app.command("locations", "[--type=<location type>]", "List the locations", (CliContext c) {
    auto options = ["$orderby": "name"];
    if (c.args.has("type"))
      options["$filter"] = eq("locationType", c.args.opt("type"));
    return listOf(c, "Locations", options, ["id", "code", "name", "locationType", "status", "place", "usageCount"]);
  }, ["type"]);

  // ── transportation ──────────────────────────────────────────────────────
  app.command("freight-orders", "[--status=<status>] [--carrier=<id>]", "List the freight orders", (CliContext c) =>
    listOf(c, "FreightOrders", filtered(c, ["$orderby": "number"], "status", "carrier"), [
      "number", "status", "originName", "destinationName", "carrierName", "transportMode", "plannedDeparture",
      "plannedArrival"
    ]), ["status", "carrier"]);
  statusCommand("freight-order-status", "freight order", "SetFreightOrderStatus",
    "draft|planned|inTransit|delivered|cancelled");
  app.command("shipments", "[--status=<status>] [--freight-order=<id>]", "List the shipments", (CliContext c) =>
    listOf(c, "Shipments", filtered(c, ["$orderby": "number"], "status", "freight-order"), [
      "number", "direction", "status", "partnerName", "freightOrderNumber", "trackingNumber", "deliveryCount"
    ]), ["status", "freight-order"]);
  statusCommand("shipment-status", "shipment", "SetShipmentStatus", "inProgress|shipped|delivered|cancelled");

  // ── deliveries ──────────────────────────────────────────────────────────
  app.command("deliveries", "[--status=<status>] [--shipment=<id>] [--overdue]", "List the deliveries",
    (CliContext c) {
    auto options = filtered(c, ["$orderby": "number"], "status", "shipment");
    if (c.args.has("overdue"))
      options["$filter"] = ("$filter" in options ? options["$filter"] ~ " and " : "") ~ "overdue eq true";
    return listOf(c, "Deliveries", options, [
      "number", "direction", "status", "partnerName", "shipmentNumber", "plannedDate", "itemCount", "totalWeightKg",
      "overdue"
    ]);
  }, ["status", "shipment", "overdue"]);
  statusCommand("delivery-status", "delivery", "SetDeliveryStatus", "picking|packed|shipped|delivered|cancelled");
  app.command("items", "<delivery>", "List the items of a delivery", (CliContext c) =>
    listOf(c, "DeliveryItems", ["$orderby": "itemNumber", "$filter": eq("deliveryId", c.operand(0, "delivery"))], [
      "itemNumber", "productId", "productDescription", "quantity", "unit", "weightKg", "volumeM3"
    ]), []);
  app.command("add-item", "<delivery> <product> <quantity> [--unit=<unit>] [--description=<text>] [--weight=<kg>]",
    "Add an item to a new delivery", (CliContext c) {
    auto p = Json(["deliveryId": Json(c.operand(0, "delivery")), "productId": Json(c.operand(1, "product")),
        "quantity": Json(c.operand(2, "quantity"))]);
    foreach (option, member; ["unit": "unit", "description": "productDescription", "weight": "weightKg",
        "volume": "volumeM3"])
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    auto r = translated!Json(() => engine.create(c.request, "DeliveryItems", p));
    return c.done(r, format("item %s of delivery '%s': %s %s %s", r["itemNumber"].get!string,
      r["deliveryNumber"].type == Json.Type.string ? r["deliveryNumber"].get!string : r["deliveryId"].get!string,
      r["quantity"].to!string, r["unit"].get!string, r["productId"].get!string));
  }, ["unit", "description", "weight", "volume"]);

  // ── warehouse ───────────────────────────────────────────────────────────
  app.command("warehouse-orders", "[--status=<status>] [--delivery=<id>]", "List the warehouse orders",
    (CliContext c) => listOf(c, "WarehouseOrders", filtered(c, ["$orderby": "number"], "status", "delivery"), [
      "number", "status", "locationName", "deliveryNumber", "assignedTo", "dueAt", "openTaskCount", "progress"
    ]), ["status", "delivery"]);
  statusCommand("warehouse-order-status", "warehouse order", "SetWarehouseOrderStatus",
    "released|inProgress|completed|cancelled");
  app.command("tasks", "[--order=<id>] [--status=<status>] [--type=<task type>]", "List the warehouse tasks",
    (CliContext c) => listOf(c, "WarehouseTasks", filtered(c, ["$orderby": "number"], "order", "status", "type"), [
      "id", "number", "taskType", "status", "warehouseOrderNumber", "productId", "quantity", "sourceBin",
      "destinationBin", "confirmedQuantity"
    ]), ["order", "status", "type"]);
  statusCommand("task-status", "warehouse task", "SetWarehouseTaskStatus", "queued|inProgress|cancelled");
  app.command("confirm", "<task> [--quantity=<n>] [--bin=<destination bin>]",
    "Confirm a queued or started warehouse task (the planned quantity unless given)", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "task"))]);
    if (c.args.has("quantity"))
      p["quantity"] = c.args.opt("quantity");
    if (c.args.has("bin"))
      p["destinationBin"] = c.args.opt("bin");
    auto r = invoke(c, "ConfirmWarehouseTask", p);
    auto text = format("task '%s' confirmed: %s of %s %s", r["number"].get!string, r["confirmedQuantity"].to!string,
      r["quantity"].to!string, r["unit"].get!string);
    if (r["difference"].type != Json.Type.null_ && r["difference"].to!string != "0")
      text ~= " (difference " ~ r["difference"].to!string ~ ")";
    return c.done(r, text);
  }, ["quantity", "bin"]);
  app.command("housekeeping", "", "Purge old log entries and remove documents cancelled long ago", (CliContext c) =>
    show(c, invoke(c, "RunHousekeeping", Json.emptyObject)), []);

  app.command("logs", "[--severity=<info|warning|error>] [--category=<category>] [--top=<n>]",
    "Show the audit log (newest first)", (CliContext c) =>
    listOf(c, "LogEntries", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")], "severity",
      "category"), ["createdAt", "severity", "category", "eventType", "actor", "message"]), ["severity", "category", "top"]);
  app.command("purge-logs", "", "Remove audit log entries beyond the retention", (CliContext c) =>
    show(c, invoke(c, "PurgeLogs", Json.emptyObject)), []);
  app.command("capabilities", "", "Show what the service supports", (CliContext c) {
    c.print(capabilitiesJson(config.storage.kind, container.security.mode, config.policy).toPrettyString ~ "\n");
    return 0;
  }, []);
  app.command("token", "<user>", "Issue an access token for a user (authMode jwt, configured jwtSecret)", (CliContext c) {
    auto t = translated!IssuedToken(() => container.ports.users.issueToken(TenantId(c.request.tenantId),
      UserAccountId(c.operand(0, "user"))));
    if (container.security.generatedSecret)
      c.print("warning: no jwtSecret configured — this token is only valid for this process\n");
    auto row = Json(["access_token": Json(t.accessToken), "token_type": Json(t.tokenType), "expires_in": Json(t.expiresIn)]);
    return c.done(row, t.accessToken);
  }, []);
  app.command("passwd", "<user> <new password>", "Set the password of a user (unlocks the account)", (CliContext c) {
    UpdateUserRequest r;
    r.tenantId = TenantId(c.request.tenantId);
    r.actor = UserId("cli");
    r.id = c.operand(0, "user");
    r.password = c.operand(1, "new password");
    auto u = translated!UserAccount(() => container.ports.users.updateUser(r));
    return c.done(Json(["id": Json(u.id.value)]), "Password of '" ~ u.id.value ~ "' changed");
  }, []);
  app.command("unlock", "<user>", "Unlock a user account", (CliContext c) =>
    show(c, invoke(c, "UnlockUser", Json(["id": Json(c.operand(0, "user"))]))), []);
  app.command("config", "", "Show the effective configuration (secrets masked)", (CliContext c) {
    c.print(config.toMaskedJson().toPrettyString ~ "\n");
    return 0;
  }, []);
  return app;
}

/// Configuration overrides from the bootstrap options.
Json[string] cliOverrides(CliArgs a) {
  Json[string] o;
  if (a.has("data-file")) {
    o["storage"] = "file";
    o["dataFile"] = a.opt("data-file");
  }
  if (a.has("database-file")) {
    o["storage"] = "sqlite";
    o["databaseFile"] = a.opt("database-file");
  }
  if (a.has("mongo-uri")) {
    o["storage"] = "mongodb";
    o["mongoUri"] = a.opt("mongo-uri");
  }
  if (a.has("storage"))
    o["storage"] = a.opt("storage");
  if (a.has("lang"))
    o["defaultLanguage"] = normalizeLanguage(a.opt("lang"), "en");
  return o;
}
