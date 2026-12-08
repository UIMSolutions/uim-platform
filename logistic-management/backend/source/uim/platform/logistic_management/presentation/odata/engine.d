/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.logistic_management.presentation.odata.engine;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates LogisticsException.
class PortProvider : IEntitySetProvider {
  protected DelegateEntitySetProvider inner;

  this(DelegateEntitySetProvider inner) {
    this.inner = inner;
  }

  Json[] list(const RequestContext ctx) {
    return translated!(Json[])(() => inner.list(ctx));
  }

  Json get(const RequestContext ctx, string key) {
    return translated!Json(() => inner.get(ctx, key));
  }

  Json create(const RequestContext ctx, Json payload) {
    return translated!Json(() => inner.create(ctx, payload));
  }

  Json update(const RequestContext ctx, string key, Json payload) {
    return translated!Json(() => inner.update(ctx, key, payload));
  }

  void remove(const RequestContext ctx, string key) {
    translated!void(() { inner.remove(ctx, key); });
  }
}

/// The OData engine of uim.service with localized errors: the messages of
/// the generic checks (scopes, unknown properties, types) follow the
/// caller's language like the business messages.
class LgmODataEngine : ODataEngine {
  this(ODataServiceModel model) {
    super(model);
  }

  override ODataPage query(const RequestContext ctx, string setName, const ODataQuery q) {
    return translated!ODataPage(() => super.query(ctx, setName, q));
  }

  override Json read(const RequestContext ctx, string setName, string key) {
    return translated!Json(() => super.read(ctx, setName, key));
  }

  override Json create(const RequestContext ctx, string setName, Json payload) {
    return translated!Json(() => super.create(ctx, setName, payload));
  }

  override Json update(const RequestContext ctx, string setName, string key, Json payload) {
    return translated!Json(() => super.update(ctx, setName, key, payload));
  }

  override void remove(const RequestContext ctx, string setName, string key) {
    translated!void(() { super.remove(ctx, setName, key); });
  }

  override Json invoke(const RequestContext ctx, string actionName, Json parameters) {
    return translated!Json(() => super.invoke(ctx, actionName, parameters));
  }
}

ODataEngine logisticsEngine(LgmPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new LgmODataEngine(logisticsModel());

  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  /// A provider over a maintained resource port; rows(t, entities) builds
  /// the rows of many entities at once (derived facts once per call).
  PortProvider resourceProvider(TEntity, TId, TInput, R)(IManageResource!(TEntity, TId, TInput) port, R rows) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => rows(tenantOf(ctx), port.list(tenantOf(ctx), caller(ctx)));
    p.onGet = (const RequestContext ctx, string key) => rows(tenantOf(ctx), [
      port.get(tenantOf(ctx), TId(key), caller(ctx))
    ])[0];
    p.onCreate = (const RequestContext ctx, Json payload) => rows(tenantOf(ctx), [
      port.create(createCommandOf!TInput(ctx, engine.enforceScopes, payload))
    ])[0];
    p.onUpdate = (const RequestContext ctx, string key, Json payload) => rows(tenantOf(ctx), [
      port.update(updateCommandOf!TInput(ctx, engine.enforceScopes, key, payload))
    ])[0];
    p.onRemove = (const RequestContext ctx, string key) { port.remove(tenantOf(ctx), TId(key), caller(ctx)); };
    return new PortProvider(p);
  }

  // ── lookups (the system view: facts, not visibility) ────────────────────
  auto system = Caller.system();

  string[string] namesOf(E)(E[] items) {
    string[string] names;
    foreach (x; items)
      names[x.id.value] = x.name;
    return names;
  }

  /// Number of entities per value of a key.
  long[string] countBy(E)(E[] items, scope string delegate(const E) @safe key) {
    long[string] n;
    foreach (x; items)
      n[key(x)]++;
    return n;
  }

  /// Numbers of documents by id.
  string[string] numbersOf(E)(E[] items) {
    string[string] numbers;
    foreach (x; items)
      numbers[x.id.value] = x.number;
    return numbers;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] carrierRows(TenantId t, Carrier[] items) {
    long[string] all, open;
    foreach (f; ports.freightOrders.list(t, system)) {
      all[f.carrierId.value]++;
      if (f.isOpen)
        open[f.carrierId.value]++;
    }
    return items.map!(c => carrierRow(c, all.get(c.id.value, 0), open.get(c.id.value, 0))).array;
  }

  Json[] locationRows(TenantId t, Location[] items) {
    long[string] usage;
    foreach (f; ports.freightOrders.list(t, system)) {
      usage[f.originLocationId.value]++;
      usage[f.destinationLocationId.value]++;
    }
    foreach (x; ports.shipments.list(t, system))
      usage[x.locationId.value]++;
    foreach (x; ports.deliveries.list(t, system))
      usage[x.locationId.value]++;
    foreach (x; ports.warehouseOrders.list(t, system))
      usage[x.locationId.value]++;
    return items.map!(l => locationRow(l, usage.get(l.id.value, 0))).array;
  }

  Json[] freightOrderRows(TenantId t, FreightOrder[] items) {
    auto locations = namesOf(ports.locations.list(t, system));
    auto carriers = namesOf(ports.carriers.list(t, system));
    auto shipments = countBy!Shipment(ports.shipments.list(t, system), (const Shipment x) => x.freightOrderId.value);
    return items.map!(f => freightOrderRow(f, FreightOrderNames(locations.get(f.originLocationId.value, ""),
        locations.get(f.destinationLocationId.value, ""), carriers.get(f.carrierId.value, "")),
        shipments.get(f.id.value, 0))).array;
  }

  Json[] shipmentRows(TenantId t, Shipment[] items) {
    auto freightOrders = numbersOf(ports.freightOrders.list(t, system));
    auto locations = namesOf(ports.locations.list(t, system));
    auto deliveries = countBy!Delivery(ports.deliveries.list(t, system), (const Delivery x) => x.shipmentId.value);
    return items.map!(x => shipmentRow(x, freightOrders.get(x.freightOrderId.value, ""),
        locations.get(x.locationId.value, ""), deliveries.get(x.id.value, 0))).array;
  }

  Json[] deliveryRows(TenantId t, Delivery[] items) {
    auto shipments = numbersOf(ports.shipments.list(t, system));
    auto locations = namesOf(ports.locations.list(t, system));
    auto orders = countBy!WarehouseOrder(ports.warehouseOrders.list(t, system),
      (const WarehouseOrder x) => x.deliveryId.value);
    DeliveryFacts[string] facts;
    foreach (i; ports.deliveryItems.list(t, system)) {
      auto f = facts.get(i.deliveryId.value, DeliveryFacts.init);
      f.items++;
      f.weightKg += i.weightKg;
      f.volumeM3 += i.volumeM3;
      facts[i.deliveryId.value] = f;
    }
    auto now = clock.now;
    return items.map!((d) {
      auto f = facts.get(d.id.value, DeliveryFacts.init);
      f.shipmentNumber = shipments.get(d.shipmentId.value, "");
      f.locationName = locations.get(d.locationId.value, "");
      f.warehouseOrders = orders.get(d.id.value, 0);
      return deliveryRow(d, f, now);
    }).array;
  }

  Json[] deliveryItemRows(TenantId t, DeliveryItem[] items) {
    Delivery[string] deliveries;
    foreach (d; ports.deliveries.list(t, system))
      deliveries[d.id.value] = d;
    return items.map!((i) {
      auto d = deliveries.get(i.deliveryId.value, Delivery.init);
      return deliveryItemRow(i, d.number, d.isNull ? "" : cast(string) d.status);
    }).array;
  }

  Json[] warehouseOrderRows(TenantId t, WarehouseOrder[] items) {
    auto deliveries = numbersOf(ports.deliveries.list(t, system));
    auto locations = namesOf(ports.locations.list(t, system));
    WarehouseOrderFacts[string] facts;
    foreach (task; ports.warehouseTasks.list(t, system)) {
      auto f = facts.get(task.warehouseOrderId.value, WarehouseOrderFacts.init);
      f.tasks++;
      if (task.isOpen)
        f.openTasks++;
      else
        f.finishedTasks++;
      facts[task.warehouseOrderId.value] = f;
    }
    return items.map!((o) {
      auto f = facts.get(o.id.value, WarehouseOrderFacts.init);
      f.deliveryNumber = deliveries.get(o.deliveryId.value, "");
      f.locationName = locations.get(o.locationId.value, "");
      return warehouseOrderRow(o, f);
    }).array;
  }

  Json[] warehouseTaskRows(TenantId t, WarehouseTask[] items) {
    auto orders = numbersOf(ports.warehouseOrders.list(t, system));
    auto locations = namesOf(ports.locations.list(t, system));
    return items.map!(x => warehouseTaskRow(x, orders.get(x.warehouseOrderId.value, ""),
        locations.get(x.locationId.value, ""))).array;
  }

  Json[] roleRows(TenantId t, Role[] items) {
    long[string] users;
    foreach (u; ports.users.listUsers(t))
      foreach (r; u.roles)
        users[r]++;
    return items.map!(r => roleRow(r, users.get(r.id.value, 0))).array;
  }

  Json userRowOf(TenantId t, UserAccount u) {
    return userRow(u, ports.users.scopesOf(t, u), clock.now);
  }

  // ── entity sets ─────────────────────────────────────────────────────────
  engine.provide("Carriers", resourceProvider(
      cast(IManageResource!(Carrier, CarrierId, CarrierInput)) ports.carriers, &carrierRows));
  engine.provide("Locations", resourceProvider(
      cast(IManageResource!(Location, LocationId, LocationInput)) ports.locations, &locationRows));
  engine.provide("FreightOrders", resourceProvider(
      cast(IManageResource!(FreightOrder, FreightOrderId, FreightOrderInput)) ports.freightOrders, &freightOrderRows));
  engine.provide("Shipments", resourceProvider(
      cast(IManageResource!(Shipment, ShipmentId, ShipmentInput)) ports.shipments, &shipmentRows));
  engine.provide("Deliveries", resourceProvider(
      cast(IManageResource!(Delivery, DeliveryId, DeliveryInput)) ports.deliveries, &deliveryRows));
  engine.provide("DeliveryItems", resourceProvider(
      cast(IManageResource!(DeliveryItem, DeliveryItemId, DeliveryItemInput)) ports.deliveryItems, &deliveryItemRows));
  engine.provide("WarehouseOrders", resourceProvider(cast(IManageResource!(WarehouseOrder, WarehouseOrderId,
      WarehouseOrderInput)) ports.warehouseOrders, &warehouseOrderRows));
  engine.provide("WarehouseTasks", resourceProvider(cast(IManageResource!(WarehouseTask, WarehouseTaskId,
      WarehouseTaskInput)) ports.warehouseTasks, &warehouseTaskRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto users = new DelegateEntitySetProvider;
  users.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    return ports.users.listUsers(t).map!(u => userRowOf(t, u)).array;
  };
  users.onGet = (const RequestContext ctx, string key) => userRowOf(tenantOf(ctx), ports.users.getUser(tenantOf(ctx),
      UserAccountId(key)));
  users.onCreate = (const RequestContext ctx, Json p) => userRowOf(tenantOf(ctx), ports.users.createUser(
      createUserRequest(ctx, p)));
  users.onUpdate = (const RequestContext ctx, string key, Json p) => userRowOf(tenantOf(ctx),
    ports.users.updateUser(updateUserRequest(ctx, key, p)));
  users.onRemove = (const RequestContext ctx, string key) {
    ports.users.deleteUser(tenantOf(ctx), UserAccountId(key), actorOf(ctx));
  };
  engine.provide("Users", new PortProvider(users));

  auto logs = new DelegateEntitySetProvider;
  logs.onList = (const RequestContext ctx) => ports.auditLog.list(tenantOf(ctx)).map!(e => logEntryRow(e)).array;
  logs.onGet = (const RequestContext ctx, string key) => logEntryRow(ports.auditLog.get(tenantOf(ctx), LogEntryId(key)));
  engine.provide("LogEntries", new PortProvider(logs));

  auto statistics = new DelegateEntitySetProvider;
  statistics.keyProperty = "tenantId";
  statistics.onGet = (const RequestContext ctx, string key) => statisticsRow(ports.statistics.compute(tenantOf(ctx)));
  engine.provide("Statistics", new PortProvider(statistics));

  // ── actions ─────────────────────────────────────────────────────────────
  void action(string name, Json delegate(const RequestContext, Json) @safe handler) {
    engine.handle(name, (const RequestContext ctx, Json p) => translated!Json(() => handler(ctx, p)));
  }

  Json one(R, E)(R rows, const RequestContext ctx, E e) {
    return rows(tenantOf(ctx), [e])[0];
  }

  action("SetCarrierStatus", (ctx, p) => one(&carrierRows, ctx, ports.carriers.setStatus(tenantOf(ctx),
      CarrierId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("SetFreightOrderStatus", (ctx, p) => one(&freightOrderRows, ctx, ports.freightOrders.setStatus(tenantOf(ctx),
      FreightOrderId(idParam(p)), idParam(p, "status"), textOf(p, "message"), caller(ctx))));
  action("SetShipmentStatus", (ctx, p) => one(&shipmentRows, ctx, ports.shipments.setStatus(tenantOf(ctx),
      ShipmentId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("SetDeliveryStatus", (ctx, p) => one(&deliveryRows, ctx, ports.deliveries.setStatus(tenantOf(ctx),
      DeliveryId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("SetWarehouseOrderStatus", (ctx, p) => one(&warehouseOrderRows, ctx, ports.warehouseOrders.setStatus(
      tenantOf(ctx), WarehouseOrderId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("SetWarehouseTaskStatus", (ctx, p) => one(&warehouseTaskRows, ctx, ports.warehouseTasks.setStatus(
      tenantOf(ctx), WarehouseTaskId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("ConfirmWarehouseTask", (ctx, p) => one(&warehouseTaskRows, ctx, ports.warehouseTasks.confirm(
      confirmTaskRequest(ctx, engine.enforceScopes, p))));
  action("RunHousekeeping", (ctx, p) => resultRow(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultRow(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultRow(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
