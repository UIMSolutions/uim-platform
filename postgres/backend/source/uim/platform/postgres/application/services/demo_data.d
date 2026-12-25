/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: instances in every interesting state with
/// bindings, configurations, backup policies, database users, extensions and
/// maintenance windows.
module uim.platform.postgres.application.services.demo_data;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// What the demo content needs of the quotas of a tenant.
enum int seedInstances = 5;
enum int seedBindings = 5; /// ditto

/// Creates the demo content; refused in tenants with instances or too small a quota.
SeedResult seedDemoData(PostgresPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  if (ports.instances.list(t, Caller.system(actor.value)).length > 0)
    throw PostgresException.ruleViolation("rule.seedNotEmpty", t.value);
  // refuse before anything is created: a half-filled tenant could not be seeded again
  auto quota = ports.tenants.quotaOf(t);
  if ((quota.instances > 0 && quota.instances < seedInstances) || (quota.bindings > 0 && quota.bindings < seedBindings))
    throw PostgresException.ruleViolation("rule.seedQuota", t.value, seedInstances.to!string, seedBindings.to!string);
  SeedResult r;
  auto manager = Caller.system("mia.manager");
  auto operator = Caller.system("otto.operator");
  if (now == 0)
    now = nowStdTime;

  // the plans of the demo content (a tenant may have replaced its default plans)
  void plan(string id, string name, string tier, int memory, bool multiAz) {
    if (ports.plans.list(t, manager).any!(p => p.id.value == id))
      return;
    PlanInput i;
    i.name = name;
    i.tier = tier;
    i.memoryGb = memory;
    i.multiAzSupported = multiAz;
    ports.plans.create(createCommand(t, manager, id, i));
  }

  void instance(string id, string name, string plan, string cloud, string region, string engine, int memory, int storage,
    bool multiAz, bool activate, string description) {
    InstanceInput i;
    i.name = name;
    i.description = description;
    i.planId = plan;
    i.hyperscaler = cloud;
    i.region = region;
    i.engineVersion = engine;
    i.memoryGb = memory;
    i.storageGb = storage;
    i.multiAz = multiAz;
    i.dbName = id.replace("-", "_");
    ports.instances.create(createCommand(t, manager, id, i));
    if (activate)
      ports.instances.activate(t, ServiceInstanceId(id), id ~ ".postgres.example.com", manager);
    r.instances++;
  }

  void binding(string id, string instanceId, string app, string sslMode, int days = 0) {
    BindingInput i;
    i.instanceId = instanceId;
    i.appId = app;
    i.name = id;
    i.sslMode = sslMode;
    if (days > 0)
      i.expiresAt = isoTimeText(plusDays(now, days));
    ports.bindings.create(createCommand(t, manager, id, i));
    r.bindings++;
  }

  void configuration(string instanceId, string[] levels, int connections, int workMem, int buffers) {
    ConfigurationInput i;
    i.instanceId = instanceId;
    i.auditLogLevels = levels;
    i.maxConnections = connections;
    i.workMem = workMem;
    i.sharedBuffersMb = buffers;
    ports.configurations.create(createCommand(t, manager, "conf-" ~ instanceId, i));
    r.configurations++;
  }

  BackupPolicyId backup(string instanceId, int retention, string window, string location) {
    BackupPolicyInput i;
    i.instanceId = instanceId;
    i.retentionPeriod = retention;
    i.backupWindow = window;
    i.backupLocation = location;
    r.backupPolicies++;
    return ports.backupPolicies.create(createCommand(t, manager, "backup-" ~ instanceId, i)).id;
  }

  void user(string id, string instanceId, string username, string[] roles) {
    DatabaseUserInput i;
    i.instanceId = instanceId;
    i.username = username;
    i.roles = roles;
    ports.databaseUsers.create(createCommand(t, manager, id, i));
    r.databaseUsers++;
  }

  void extension(string id, string instanceId, string name, string version_, string schema) {
    ExtensionInput i;
    i.instanceId = instanceId;
    i.extensionName = name;
    i.extensionVersion = version_;
    i.schema_ = schema;
    ports.extensions.create(createCommand(t, manager, id, i));
    r.extensions++;
  }

  MaintenanceWindowId maintenance(string instanceId, string day, int hour, int duration) {
    MaintenanceWindowInput i;
    i.instanceId = instanceId;
    i.dayOfWeek = day;
    i.startHourUtc = hour;
    i.durationHours = duration;
    r.maintenanceWindows++;
    return ports.maintenanceWindows.create(createCommand(t, manager, "window-" ~ instanceId, i)).id;
  }

  plan("standard", "Standard", "standard", 64, false);
  plan("premium", "Premium", "premium", 512, true);

  // ── instances ───────────────────────────────────────────────────────────
  instance("orders", "Orders", "premium", "aws", "eu-central-1", "16", 128, 2000, true, true,
    "Orders and invoices of the web shop");
  instance("analytics", "Analytics", "standard", "azure", "westeurope", "16", 32, 1000, false, true,
    "Read models of the reporting");
  instance("geo", "Geo Services", "standard", "gcp", "europe-west3", "15", 16, 250, false, true,
    "Locations of stores and customers");
  instance("legacy", "Legacy CRM", "standard", "aws", "us-east-1", "13", 8, 100, false, true, "Replaced at the end of the year");
  instance("sandbox", "Sandbox", "standard", "aws", "eu-central-1", "17", 4, 20, false, false, "Ordered, not activated yet");

  // ── bindings ────────────────────────────────────────────────────────────
  binding("shop-backend", "orders", "shop-backend", "verify-full");
  binding("invoice-service", "orders", "invoice-service", "require");
  binding("audit-2026", "orders", "auditor-tool", "require", 5);
  binding("dashboards", "analytics", "sac-dashboards", "verify-ca");
  binding("store-finder", "geo", "store-finder", "require");

  // ── engine settings ─────────────────────────────────────────────────────
  configuration("orders", ["DDL", "ROLE", "WRITE"], 800, 16_384, 32_768);
  configuration("analytics", ["DDL"], 200, 65_536, 8192);
  configuration("geo", [], 100, 8192, 4096);

  // ── backups: one instance without, one failed ───────────────────────────
  ports.backupPolicies.run(t, backup("orders", 35, "01:00-02:00", "s3://backups/orders"), "", operator);
  ports.backupPolicies.run(t, backup("analytics", 14, "03:00-04:00", "azure://backups/analytics"),
    "The storage account is not reachable", operator);
  backup("legacy", 7, "04:00-05:00", "s3://backups/legacy");

  // ── users inside the databases ──────────────────────────────────────────
  user("orders-app", "orders", "orders_app", ["readwrite"]);
  user("orders-dba", "orders", "orders_dba", ["admin", "replication"]);
  user("reporting", "analytics", "reporting", ["readonly"]);
  user("intern", "analytics", "summer_intern", ["readonly"]);
  user("geo-app", "geo", "geo_app", ["readwrite"]);
  ports.databaseUsers.lock(t, DatabaseUserId("intern"), operator);

  // ── extensions ──────────────────────────────────────────────────────────
  extension("orders-pgcrypto", "orders", "pgcrypto", "1.3", "public");
  extension("orders-stats", "orders", "pg_stat_statements", "1.10", "public");
  extension("geo-postgis", "geo", "postgis", "3.4", "geo");
  extension("analytics-vector", "analytics", "vector", "0.7", "public");
  ExtensionInput broken;
  broken.status = "failed";
  ports.extensions.update(updateCommand(t, manager, "analytics-vector", broken, "status"));

  // ── maintenance ─────────────────────────────────────────────────────────
  maintenance("orders", "Sunday", 2, 2);
  auto done = maintenance("analytics", "Saturday", 22, 1);
  ports.maintenanceWindows.start(t, done, operator);
  ports.maintenanceWindows.complete(t, done, operator);
  maintenance("geo", "Wednesday", 3, 1);

  // the legacy system is only started for audits
  ports.instances.stop(t, ServiceInstanceId("legacy"), operator);
  return r;
}
