/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.logistic_management.persistence.repositories.repositories;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Carrier", "Carrier", "CarrierId", "carriers"));
mixin(repositoryClass("Location", "Location", "LocationId", "locations"));
mixin(repositoryClass("FreightOrder", "FreightOrder", "FreightOrderId", "freightOrders"));
mixin(repositoryClass("Shipment", "Shipment", "ShipmentId", "shipments"));
mixin(repositoryClass("Delivery", "Delivery", "DeliveryId", "deliveries"));
mixin(repositoryClass("DeliveryItem", "DeliveryItem", "DeliveryItemId", "deliveryItems"));
mixin(repositoryClass("WarehouseOrder", "WarehouseOrder", "WarehouseOrderId", "warehouseOrders"));
mixin(repositoryClass("WarehouseTask", "WarehouseTask", "WarehouseTaskId", "warehouseTasks"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class LogEntryRepository : DocumentRepository!(LogEntry, LogEntryId), ILogEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.logs);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(LogEntry, LogEntryId).removeBefore(t, "createdAt", cutoff);
  }

  size_t countSince(TenantId t, long since, bool warningsOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!warningsOnly || textField(doc, "severity") != cast(string) LogSeverity.info))
        n++;
    return n;
  }
}

/// All repositories over one document store.
LgmRepositories createRepositories(IDocumentStore store) {
  LgmRepositories r;
  r.carriers = new CarrierRepository(store);
  r.locations = new LocationRepository(store);
  r.freightOrders = new FreightOrderRepository(store);
  r.shipments = new ShipmentRepository(store);
  r.deliveries = new DeliveryRepository(store);
  r.deliveryItems = new DeliveryItemRepository(store);
  r.warehouseOrders = new WarehouseOrderRepository(store);
  r.warehouseTasks = new WarehouseTaskRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  return r;
}

///
unittest {
  auto repos = createRepositories(new MemoryDocumentStore);
  auto t = TenantId("t");
  foreach (i, at; [10L, 20L, 30L]) {
    LogEntry e;
    e.id = LogEntryId("e" ~ i.to!string);
    e.tenantId = t;
    e.createdAt = at;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  DeliveryItem item;
  item.id = DeliveryItemId("i");
  item.tenantId = t;
  item.deliveryId = DeliveryId("d1");
  item.quantity = 2.5;
  repos.deliveryItems.save(item);
  assert(repos.deliveryItems.findByReference(t, "deliveryId", "d1")[0].quantity == 2.5);
  assert(repos.deliveryItems.removeByReference(t, "deliveryId", "d1") == 1 && repos.deliveryItems.countAll(t) == 0);
}
