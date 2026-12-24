/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: accounts in every interesting state with
/// connectors, warehouses, databases, data product shares and roles, and
/// provisioning requests along the workflow.
module uim.platform.snowflake.application.services.demo_data;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// What the demo content needs of the quotas of a plan.
enum int seedAccounts = 4;
enum int seedWarehouses = 5; /// ditto

/// Creates the demo content; refused in tenants with accounts or too small a plan.
SeedResult seedDemoData(SnowflakePorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  if (ports.accounts.list(t, Caller.system(actor.value)).length > 0)
    throw SnowflakeException.ruleViolation("rule.seedNotEmpty", t.value);
  // refuse before anything is created: a half-filled tenant could not be seeded again
  auto quota = ports.tenants.quotaOf(t);
  if ((quota.accounts > 0 && quota.accounts < seedAccounts) || (quota.warehouses > 0 && quota.warehouses < seedWarehouses))
    throw SnowflakeException.ruleViolation("rule.seedQuota", t.value, seedAccounts.to!string, seedWarehouses.to!string);
  SeedResult r;
  auto manager = Caller.system("mia.manager");
  auto operator = Caller.system("otto.operator");

  void account(string id, string name, string region, string status) {
    AccountInput i;
    i.name = name;
    i.region = region;
    i.adminEmail = "admin." ~ id ~ "@example.com";
    i.adminFirstName = "Ada";
    i.adminLastName = "Admin";
    i.entitlementSystemId = "ENT-" ~ id;
    ports.accounts.create(createCommand(t, manager, id, i));
    if (status != "pending")
      ports.accounts.activate(t, SnowflakeAccountId(id), "https://" ~ id ~ ".snowflakecomputing.com",
        "https://app.snowflake.com/activate/" ~ id, manager);
    r.accounts++;
  }

  void connector(string id, string accountId, string name, string bdcTenant, string description) {
    ConnectorInput i;
    i.accountId = accountId;
    i.name = name;
    i.description = description;
    i.invitationLink = "https://bdc.example.com/invitations/" ~ id;
    ports.connectors.create(createCommand(t, manager, id, i));
    if (bdcTenant.length)
      ports.connectors.enroll(t, ZerocopyConnectorId(id), bdcTenant, manager);
    r.connectors++;
  }

  void warehouse(string id, string accountId, string name, string size, int autoSuspend, bool start, string comment) {
    WarehouseInput i;
    i.accountId = accountId;
    i.name = name;
    i.size = size;
    i.autoSuspend = autoSuspend;
    i.comment = comment;
    ports.warehouses.create(createCommand(t, manager, id, i));
    if (start)
      ports.warehouses.start(t, SnowflakeWarehouseId(id), operator);
    r.warehouses++;
  }

  void database(string id, string accountId, string name, int retention, string comment) {
    DatabaseInput i;
    i.accountId = accountId;
    i.name = name;
    i.retentionDays = retention;
    i.comment = comment;
    ports.databases.create(createCommand(t, manager, id, i));
    r.databases++;
  }

  void share(string id, string accountId, string connectorId, string product, string name, int tables, bool sync,
    string comment) {
    ShareInput i;
    i.accountId = accountId;
    i.connectorId = connectorId;
    i.dataProductId = product;
    i.shareName = name;
    i.tableCount = tables;
    i.comment = comment;
    ports.shares.create(createCommand(t, manager, id, i));
    if (sync)
      ports.shares.sync(t, DataProductShareId(id), operator);
    r.shares++;
  }

  void role(string id, string accountId, string name, string[] privileges, string description) {
    SnowflakeRoleInput i;
    i.accountId = accountId;
    i.name = name;
    i.privileges = privileges;
    i.description = description;
    ports.snowflakeRoles.create(createCommand(t, manager, id, i));
    r.snowflakeRoles++;
  }

  ProvisioningRequestId request(string id, string name, string region, string first, string last) {
    RequestInput i;
    i.accountName = name;
    i.region = region;
    i.adminFirstName = first;
    i.adminLastName = last;
    i.adminEmail = (first ~ "." ~ last).toLower ~ "@example.com";
    r.requests++;
    return ports.requests.create(createCommand(t, operator, id, i)).id;
  }

  // ── accounts ────────────────────────────────────────────────────────────
  account("analytics", "Corporate Analytics", "aws-eu-central-1", "active");
  account("sandbox", "Data Science Sandbox", "azure-westeurope", "active");
  account("legacy", "Legacy Reporting", "aws-us-east-1", "active");

  // ── zero-copy connectors to SAP Business Data Cloud ─────────────────────
  connector("bdc-prod", "analytics", "BDC Production", "bdc-eu10-prod", "Data products of the production landscape");
  connector("bdc-hr", "analytics", "BDC People Data", "bdc-eu10-hr", "Data products of SAP SuccessFactors");
  connector("bdc-sandbox", "sandbox", "BDC Sandbox", "", "Invitation sent, not enrolled yet");

  // ── warehouses ──────────────────────────────────────────────────────────
  warehouse("etl-wh", "analytics", "ETL_WH", "Large", 0, true, "Nightly loads; runs without auto suspend");
  warehouse("bi-wh", "analytics", "BI_WH", "Medium", 300, true, "Dashboards of SAP Analytics Cloud");
  warehouse("adhoc-wh", "analytics", "ADHOC_WH", "X-Small", 60, false, "Queries of the analysts");
  warehouse("ml-wh", "sandbox", "ML_WH", "2X-Large", 600, false, "Training of forecast models");
  warehouse("legacy-wh", "legacy", "REPORT_WH", "Small", 600, true, "Reports of the old warehouse");

  // ── databases ───────────────────────────────────────────────────────────
  database("sales-db", "analytics", "SALES", 30, "Orders, deliveries and invoices");
  database("finance-db", "analytics", "FINANCE", 90, "Universal journal and cost centers");
  database("staging-db", "analytics", "STAGING", 7, "Landing zone, dropped after the migration");
  database("features-db", "sandbox", "FEATURE_STORE", 1, "Features of the forecast models");
  ports.databases.drop(t, SnowflakeDatabaseId("staging-db"), manager);

  // ── data product shares ─────────────────────────────────────────────────
  share("sales-orders", "analytics", "bdc-prod", "sap.s4com:SalesOrder:v1", "SALES_ORDERS", 12, true,
    "Sales orders and items");
  share("cost-centers", "analytics", "bdc-prod", "sap.s4com:CostCenter:v1", "COST_CENTERS", 4, true, "Master data");
  share("workforce", "analytics", "bdc-hr", "sap.sf:WorkforcePerson:v1", "WORKFORCE", 9, true, "Headcount reporting");
  share("materials", "sandbox", "bdc-sandbox", "sap.s4com:Product:v1", "MATERIALS", 6, false,
    "Waits for the enrollment of the connector");
  ShareInput broken;
  broken.status = "error";
  ports.shares.update(updateCommand(t, manager, "workforce", broken, "status"));

  // ── roles inside the accounts ───────────────────────────────────────────
  role("analyst", "analytics", "ANALYST", ["USAGE", "SELECT"], "Reads every schema");
  role("loader", "analytics", "LOADER", ["USAGE", "SELECT", "INSERT", "UPDATE", "DELETE", "CREATE TABLE"], "Runs the loads");
  role("scientist", "sandbox", "DATA_SCIENTIST", ["USAGE", "SELECT", "CREATE TABLE", "CREATE SCHEMA", "OPERATE"],
    "Works in the sandbox");

  // the legacy account is suspended: its running warehouse goes off with it
  ports.accounts.suspend(t, SnowflakeAccountId("legacy"), manager);

  // ── provisioning requests ───────────────────────────────────────────────
  auto done = request("req-marketing", "Marketing Insights", "aws-eu-central-1", "Mara", "Marketing");
  ports.requests.process(t, done, manager);
  ports.requests.complete(t, done, "", manager); // creates the (pending) account
  r.accounts++;
  ports.requests.process(t, request("req-supply", "Supply Chain Control Tower", "azure-westeurope", "Sven", "Supply"),
    manager);
  auto failed = request("req-asia", "APAC Reporting", "aws-ap-southeast-1", "Aiko", "Asia");
  ports.requests.process(t, failed, manager);
  ports.requests.fail(t, failed, "The region is not part of the entitlement", manager);
  request("req-finance", "Group Finance", "aws-eu-central-1", "Fred", "Finance");
  return r;
}
