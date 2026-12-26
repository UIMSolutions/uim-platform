/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST controller, the CLI and the GUI.
module uim.platform.service_manager.presentation.odata.engine;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates ServiceManagerException and records
/// the changes in the audit log. subject: "instance", … ("" = the use case
/// records its changes itself).
class PortProvider : IEntitySetProvider {
  protected DelegateEntitySetProvider inner;
  protected IAuditTrail audit;
  protected string subject;

  this(DelegateEntitySetProvider inner, IAuditTrail audit = null, string subject = "") {
    this.inner = inner;
    this.audit = audit;
    this.subject = subject;
  }

  Json[] list(const RequestContext ctx) {
    return translated!(Json[])(() => inner.list(ctx));
  }

  Json get(const RequestContext ctx, string key) {
    return translated!Json(() => inner.get(ctx, key));
  }

  Json create(const RequestContext ctx, Json payload) {
    auto row = translated!Json(() => inner.create(ctx, payload));
    record(ctx, "created", textOf(row, "id"), row);
    return row;
  }

  Json update(const RequestContext ctx, string key, Json payload) {
    auto row = translated!Json(() => inner.update(ctx, key, payload));
    record(ctx, "updated", key, row);
    return row;
  }

  void remove(const RequestContext ctx, string key) {
    auto row = subject.length ? get(ctx, key) : Json.emptyObject; // the log keeps the name
    translated!void(() { inner.remove(ctx, key); });
    record(ctx, "deleted", key, row);
  }

  /// Only the name goes into the log: rows may carry credentials.
  protected void record(const RequestContext ctx, string change, string id, Json row) {
    if (audit is null || subject.length == 0)
      return;
    auto name = textOf(row, "name").length ? textOf(row, "name") : textOf(row, "key");
    audit.record(subject ~ "." ~ change, tenantOf(ctx), actorOf(ctx), id, name.length ? Json(["name": Json(name)])
        : Json.emptyObject);
  }
}

/// The generic engine with localized messages (scopes, unknown properties, types).
class ServiceManagerODataEngine : ODataEngine {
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

private size_t[string] countBy(T)(T[] items, scope string delegate(const T) @safe keyOf) {
  size_t[string] counts;
  foreach (item; items)
    counts[keyOf(item)]++;
  return counts;
}

/// id → name of the entities a list refers to (read once per list).
private string[string] namesOf(T)(T[] items) {
  string[string] names;
  foreach (item; items)
    names[item.id.value] = item.name;
  return names;
}

/// The names of the plan, offering and platform of instances.
private struct InstanceNames {
  string[string] plans, offerings, platforms;

  static InstanceNames read(ServiceManagerPorts ports, TenantId t) {
    return InstanceNames(namesOf(ports.plans.listPlans(t)), namesOf(ports.offerings.listOfferings(t)),
      namesOf(ports.platforms.listPlatforms(t)));
  }

  Json applyTo(Json row, const ServiceInstance i) const {
    row["planName"] = plans.get(i.planId.value, "");
    row["offeringName"] = offerings.get(i.offeringId.value, "");
    row["platformName"] = platforms.get(i.platformId.value, "");
    return row;
  }
}

private Json named(Json row, string property, const string[string] names, string id) {
  row[property] = names.get(id, "");
  return row;
}

ODataEngine serviceManagerEngine(ServiceManagerPorts ports, IClock clock, IAuditTrail audit, size_t maxPageSize = 0) {
  auto engine = new ServiceManagerODataEngine(serviceManagerModel());

  // ── Platforms ─────────────────────────────────────────────────────────────
  auto platforms = new DelegateEntitySetProvider;
  platforms.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    auto used = countBy(ports.instances.listInstances(t), (const ServiceInstance i) => i.platformId.value);
    Json[] rows;
    foreach (e; ports.platforms.listPlatforms(t))
      rows ~= platformRow(e, used.get(e.id.value, 0));
    return rows;
  };
  platforms.onGet = (const RequestContext ctx, string key) {
    auto t = tenantOf(ctx);
    auto e = ports.platforms.getPlatform(t, PlatformId(key));
    return platformRow(e, ports.instances.listInstances(t).count!(i => i.platformId == e.id));
  };
  platforms.onCreate = (const RequestContext ctx, Json p) => platformRow(ports.platforms.registerPlatform(
      registerPlatformRequest(ctx, p)));
  platforms.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.platforms.updatePlatform(updatePlatformRequest(ctx, key, p));
    return platforms.onGet(ctx, key);
  };
  platforms.onRemove = (const RequestContext ctx, string key) {
    ports.platforms.deregisterPlatform(tenantOf(ctx), PlatformId(key));
  };

  // ── Service brokers ───────────────────────────────────────────────────────
  auto brokers = new DelegateEntitySetProvider;
  brokers.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    auto owned = countBy(ports.offerings.listOfferings(t), (const ServiceOffering o) => o.brokerId.value);
    Json[] rows;
    foreach (e; ports.brokers.listBrokers(t))
      rows ~= brokerRow(e, owned.get(e.id.value, 0));
    return rows;
  };
  brokers.onGet = (const RequestContext ctx, string key) {
    auto t = tenantOf(ctx);
    auto e = ports.brokers.getBroker(t, ServiceBrokerId(key));
    return brokerRow(e, ports.offerings.listOfferings(t).count!(o => o.brokerId == e.id));
  };
  brokers.onCreate = (const RequestContext ctx, Json p) => brokerRow(ports.brokers.registerBroker(registerBrokerRequest(ctx, p)));
  brokers.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.brokers.updateBroker(updateBrokerRequest(ctx, key, p));
    return brokers.onGet(ctx, key);
  };
  brokers.onRemove = (const RequestContext ctx, string key) {
    ports.brokers.deregisterBroker(tenantOf(ctx), ServiceBrokerId(key));
  };

  // ── Service offerings ─────────────────────────────────────────────────────
  auto offerings = new DelegateEntitySetProvider;
  offerings.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    auto owned = countBy(ports.plans.listPlans(t), (const ServicePlan p) => p.offeringId.value);
    Json[] rows;
    foreach (e; ports.offerings.listOfferings(t))
      rows ~= offeringRow(e, owned.get(e.id.value, 0));
    return rows;
  };
  offerings.onGet = (const RequestContext ctx, string key) {
    auto t = tenantOf(ctx);
    auto e = ports.offerings.getOffering(t, ServiceOfferingId(key));
    return offeringRow(e, ports.plans.listPlans(t).count!(p => p.offeringId == e.id));
  };
  offerings.onCreate = (const RequestContext ctx, Json p) => offeringRow(ports.offerings.createOffering(
      createOfferingRequest(ctx, p)));
  offerings.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.offerings.updateOffering(updateOfferingRequest(ctx, key, p));
    return offerings.onGet(ctx, key);
  };
  offerings.onRemove = (const RequestContext ctx, string key) {
    ports.offerings.deleteOffering(tenantOf(ctx), ServiceOfferingId(key));
  };

  // ── Service plans ─────────────────────────────────────────────────────────
  auto plans = new DelegateEntitySetProvider;
  plans.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    auto used = countBy(ports.instances.listInstances(t), (const ServiceInstance i) => i.planId.value);
    Json[] rows;
    auto names = namesOf(ports.offerings.listOfferings(t));
    foreach (e; ports.plans.listPlans(t))
      rows ~= named(planRow(e, used.get(e.id.value, 0)), "offeringName", names, e.offeringId.value);
    return rows;
  };
  plans.onGet = (const RequestContext ctx, string key) {
    auto t = tenantOf(ctx);
    auto e = ports.plans.getPlan(t, ServicePlanId(key));
    return named(planRow(e, ports.instances.listInstances(t).count!(i => i.planId == e.id)), "offeringName",
      namesOf(ports.offerings.listOfferings(t)), e.offeringId.value);
  };
  plans.onCreate = (const RequestContext ctx, Json p) => plans.onGet(ctx, ports.plans.createPlan(createPlanRequest(ctx, p)).id.value);
  plans.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.plans.updatePlan(updatePlanRequest(ctx, key, p));
    return plans.onGet(ctx, key);
  };
  plans.onRemove = (const RequestContext ctx, string key) {
    ports.plans.deletePlan(tenantOf(ctx), ServicePlanId(key));
  };

  // ── Service instances ─────────────────────────────────────────────────────
  auto instances = new DelegateEntitySetProvider;
  instances.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    auto bound = countBy(ports.bindings.listBindings(t), (const ServiceBinding b) => b.instanceId.value);
    Json[] rows;
    auto names = InstanceNames.read(ports, t);
    foreach (e; ports.instances.listInstances(t))
      rows ~= names.applyTo(instanceRow(e, bound.get(e.id.value, 0)), e);
    return rows;
  };
  instances.onGet = (const RequestContext ctx, string key) {
    auto t = tenantOf(ctx);
    auto e = ports.instances.getInstance(t, ServiceInstanceId(key));
    return InstanceNames.read(ports, t).applyTo(instanceRow(e, ports.bindings.listBindings(t)
        .count!(b => b.instanceId == e.id)), e);
  };
  instances.onCreate = (const RequestContext ctx, Json p) => instances.onGet(ctx, ports.instances.provisionInstance(
      provisionInstanceRequest(ctx, p)).id.value);
  instances.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.instances.updateInstance(updateInstanceRequest(ctx, key, p));
    return instances.onGet(ctx, key);
  };
  instances.onRemove = (const RequestContext ctx, string key) {
    ports.instances.deprovisionInstance(tenantOf(ctx), ServiceInstanceId(key), actorOf(ctx));
  };

  // ── Service bindings ──────────────────────────────────────────────────────
  auto bindings = new DelegateEntitySetProvider;
  bindings.onList = (const RequestContext ctx) {
    Json[] rows;
    auto names = namesOf(ports.instances.listInstances(tenantOf(ctx)));
    foreach (e; ports.bindings.listBindings(tenantOf(ctx)))
      rows ~= named(bindingRow(e), "instanceName", names, e.instanceId.value);
    return rows;
  };
  bindings.onGet = (const RequestContext ctx, string key) {
    auto e = ports.bindings.getBinding(tenantOf(ctx), ServiceBindingId(key));
    return named(bindingRow(e), "instanceName", namesOf(ports.instances.listInstances(tenantOf(ctx))), e.instanceId.value);
  };
  bindings.onCreate = (const RequestContext ctx, Json p) => bindings.onGet(ctx, ports.bindings.createBinding(
      createBindingRequest(ctx, p)).id.value);
  bindings.onRemove = (const RequestContext ctx, string key) {
    ports.bindings.deleteBinding(tenantOf(ctx), ServiceBindingId(key), actorOf(ctx));
  };

  // ── Operations ────────────────────────────────────────────────────────────
  auto operations = new DelegateEntitySetProvider;
  operations.onList = (const RequestContext ctx) {
    Json[] rows;
    foreach (e; ports.operations.listOperations(tenantOf(ctx)))
      rows ~= operationRow(e);
    return rows;
  };
  operations.onGet = (const RequestContext ctx, string key) => operationRow(ports.operations.getOperation(tenantOf(ctx),
      OperationId(key)));
  operations.onRemove = (const RequestContext ctx, string key) {
    ports.operations.deleteOperation(tenantOf(ctx), OperationId(key));
  };

  // ── Labels ────────────────────────────────────────────────────────────────
  auto labels = new DelegateEntitySetProvider;
  labels.onList = (const RequestContext ctx) {
    Json[] rows;
    foreach (e; ports.labels.listLabels(tenantOf(ctx)))
      rows ~= labelRow(e);
    return rows;
  };
  labels.onGet = (const RequestContext ctx, string key) => labelRow(ports.labels.getLabel(tenantOf(ctx), LabelId(key)));
  labels.onCreate = (const RequestContext ctx, Json p) => labelRow(ports.labels.createLabel(createLabelRequest(ctx, p)));
  labels.onUpdate = (const RequestContext ctx, string key, Json p) => labelRow(ports.labels.updateLabel(
      updateLabelRequest(ctx, key, p)));
  labels.onRemove = (const RequestContext ctx, string key) {
    ports.labels.deleteLabel(tenantOf(ctx), LabelId(key));
  };

  // ── Statistics (singleton) ────────────────────────────────────────────────
  auto statistics = new DelegateEntitySetProvider;
  statistics.keyProperty = "tenantId";
  statistics.onGet = (const RequestContext ctx, string key) => statisticsRow(ports.statistics.compute(tenantOf(ctx)));

  engine.provide("Platforms", new PortProvider(platforms, audit, "platform"))
    .provide("ServiceBrokers", new PortProvider(brokers, audit, "broker"))
    .provide("ServiceOfferings", new PortProvider(offerings, audit, "offering"))
    .provide("ServicePlans", new PortProvider(plans, audit, "plan"))
    .provide("ServiceInstances", new PortProvider(instances, audit, "instance"))
    .provide("ServiceBindings", new PortProvider(bindings, audit, "binding"))
    .provide("Operations", new PortProvider(operations, audit, "operation"))
    .provide("Labels", new PortProvider(labels, audit, "label"))
    .provide("Statistics", new PortProvider(statistics));

  // ── Actions ───────────────────────────────────────────────────────────────
  engine.handle("SyncBrokerCatalog", (const RequestContext ctx, Json p) => translated!Json(() {
      auto result = ports.catalogSync.syncCatalog(tenantOf(ctx), ServiceBrokerId(textOf(p, "brokerId")), actorOf(ctx));
      audit.record("broker.synced", tenantOf(ctx), actorOf(ctx), textOf(p, "brokerId"), Json(["name": Json(result.brokerName)]));
      return syncResultRow(result);
    }));
  engine.handle("CompleteOperation", (const RequestContext ctx, Json p) => translated!Json(() {
      auto result = operationResultRow(ports.operations.completeOperation(completeOperationRequest(ctx, p)));
      audit.record("operation.completed", tenantOf(ctx), actorOf(ctx), textOf(p, "operationId"),
        Json(["status": result["status"]]));
      return result;
    }));

  engine.handle("SeedDemoData", (const RequestContext ctx, Json p) => translated!Json(() {
      auto result = seedDemoData(ports, tenantOf(ctx), actorOf(ctx));
      audit.record("demo.seeded", tenantOf(ctx), actorOf(ctx), "", Json.emptyObject);
      auto row = Json.emptyObject;
      static foreach (name; ["platforms", "brokers", "offerings", "plans", "instances", "bindings", "labels"])
        row[name] = __traits(getMember, result, name);
      return row;
    }));

  provideAdministration(engine, ports, clock);

  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}

/// Tenants, roles, users and the audit log. The use cases check the scopes of the caller themselves.
private void provideAdministration(ODataEngine engine, ServiceManagerPorts ports, IClock clock) {
  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  PortProvider resource(TEntity, TId, TInput)(IManageResource!(TEntity, TId, TInput) port,
    Json delegate(const RequestContext, TEntity) @safe row) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => port.list(tenantOf(ctx), caller(ctx)).map!(e => row(ctx, e)).array;
    p.onGet = (const RequestContext ctx, string key) => row(ctx, port.get(tenantOf(ctx), TId(key), caller(ctx)));
    p.onCreate = (const RequestContext ctx, Json payload) => row(ctx, port.create(createCommandOf!TInput(ctx,
        engine.enforceScopes, payload)));
    p.onUpdate = (const RequestContext ctx, string key, Json payload) => row(ctx, port.update(updateCommandOf!TInput(ctx,
        engine.enforceScopes, key, payload)));
    p.onRemove = (const RequestContext ctx, string key) { port.remove(tenantOf(ctx), TId(key), caller(ctx)); };
    return new PortProvider(p);
  }

  engine.provide("Tenants", resource!(TenantEntry, TenantEntryId, TenantInput)(ports.tenants,
      (const RequestContext ctx, TenantEntry e) {
      auto t = TenantId(e.id.value);
      return tenantRow(e, ports.instances.listInstances(t).length, ports.users.listUsers(t).length);
    }));
  engine.provide("Roles", resource!(Role, RoleId, RoleInput)(ports.roles, (const RequestContext ctx, Role r) =>
      roleRow(r, ports.users.listUsers(tenantOf(ctx)).count!(u => u.hasRole(r.id.value)))));

  // files: created by an upload (REST, web console, CLI); the instance names are read once per list
  auto files = new DelegateEntitySetProvider;
  files.onList = (const RequestContext ctx) {
    auto names = namesOf(ports.instances.listInstances(tenantOf(ctx)));
    return ports.files.list(tenantOf(ctx), caller(ctx)).map!(f => fileRow(f, names.get(f.instanceId.value, ""))).array;
  };
  files.onGet = (const RequestContext ctx, string key) {
    auto f = ports.files.get(tenantOf(ctx), StoredFileId(key), caller(ctx));
    return fileRow(f, namesOf(ports.instances.listInstances(tenantOf(ctx))).get(f.instanceId.value, ""));
  };
  files.onUpdate = (const RequestContext ctx, string key, Json p) {
    ports.files.update(updateCommandOf!FileInput(ctx, engine.enforceScopes, key, p));
    return files.onGet(ctx, key);
  };
  files.onRemove = (const RequestContext ctx, string key) {
    ports.files.remove(tenantOf(ctx), StoredFileId(key), caller(ctx));
  };
  engine.provide("Files", new PortProvider(files));

  Json rowOf(const RequestContext ctx, UserAccount u) {
    return userRow(u, ports.users.scopesOf(tenantOf(ctx), u), clock.now);
  }

  auto users = new DelegateEntitySetProvider;
  users.onList = (const RequestContext ctx) => ports.users.listUsers(tenantOf(ctx)).map!(u => rowOf(ctx, u)).array;
  users.onGet = (const RequestContext ctx, string key) => rowOf(ctx, ports.users.getUser(tenantOf(ctx), UserAccountId(key)));
  users.onCreate = (const RequestContext ctx, Json p) => rowOf(ctx, ports.users.createUser(createUserRequest(ctx, p)));
  users.onUpdate = (const RequestContext ctx, string key, Json p) => rowOf(ctx, ports.users.updateUser(
      updateUserRequest(ctx, key, p)));
  users.onRemove = (const RequestContext ctx, string key) {
    ports.users.deleteUser(tenantOf(ctx), UserAccountId(key), actorOf(ctx));
  };
  engine.provide("Users", new PortProvider(users));

  auto logs = new DelegateEntitySetProvider;
  logs.onList = (const RequestContext ctx) => ports.auditLog.list(tenantOf(ctx)).map!(e => logEntryRow(e)).array;
  logs.onGet = (const RequestContext ctx, string key) => logEntryRow(ports.auditLog.get(tenantOf(ctx), LogEntryId(key)));
  engine.provide("LogEntries", new PortProvider(logs));

  engine.handle("UnlockUser", (const RequestContext ctx, Json p) => translated!Json(() => rowOf(ctx,
      ports.users.unlockUser(tenantOf(ctx), UserAccountId(textOf(p, "id")), actorOf(ctx)))));
  engine.handle("PurgeLogs", (const RequestContext ctx, Json p) => translated!Json(() => Json([
      "entries": Json(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx)).entries)
    ])));
}
