/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: connections to SAP Datasphere, SAP HANA,
/// SAP S/4HANA and uploaded files (one with a failing check), and stories,
/// dashboards, models, a planning view and a dataset in several states.
module uim.platform.analytics.application.services.demo_data;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(AnalyticsPorts ports, TenantId t, UserId actor) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.connections.list(t, system).length > 0 || ports.assets.list(t, system).length > 0)
    throw AnalyticsException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto modeler = Caller.system("mia.modeler");

  void connection(string id, string name, string description, string type, string mode, string auth,
    string sourceSystem, string url, string user = "", string schema = "") {
    ConnectionInput i;
    i.name = name;
    i.description = description;
    i.connectionType = type;
    i.mode = mode;
    i.authentication = auth;
    i.sourceSystem = sourceSystem;
    i.url = url;
    i.technicalUser = user;
    i.defaultSchema = schema;
    ports.connections.create(createCommand(t, modeler, id, i));
    ports.connections.check(t, ConnectionId(id), modeler);
    r.connections++;
  }

  connection("dsp-eu", "Datasphere EU", "Finance and sales spaces of SAP Datasphere (live)", "datasphere", "live",
    "sso", "sap-datasphere-eu10", "https://dsp-eu10.example.com", "", "FINANCE");
  connection("hana-prod", "HANA Production", "Calculation views of the production SAP HANA", "hana", "live", "basic",
    "sap-hana-prod", "https://hana-prod.example.com:443", "ANALYTICS_TECH", "_SYS_BIC");
  connection("s4-import", "S/4HANA Import", "Nightly import of sales orders from SAP S/4HANA", "s4hana", "import",
    "oauth2", "sap-s4hana-p01", "https://s4.example.com/sap/opu/odata4", "S4_IMPORT");
  connection("files", "Uploaded files", "CSV and Excel uploads", "file", "import", "none", "uploads", "");
  // a SQL connection whose address is no JDBC URL: the check fails
  connection("warehouse", "Legacy warehouse", "PostgreSQL warehouse (migration pending)", "sql", "import", "basic",
    "pg-dwh", "https://dwh.example.com", "REPORTING");

  void asset(string id, string name, string kind, string connectionId, string folder, string[] dimensions,
    string[] measures, string[] tags, string description, bool publish, string visibility = "team") {
    AssetInput i;
    i.name = name;
    i.kind = kind;
    i.connectionId = connectionId;
    i.folder = folder;
    i.dimensions = dimensions;
    i.measures = measures;
    i.tags = tags;
    i.description = description;
    i.visibility = visibility;
    ports.assets.create(createCommand(t, modeler, id, i));
    r.assets++;
    if (publish) {
      ports.assets.transition(t, AssetId(id), AssetAction.publish, modeler);
      r.published++;
    }
  }

  asset("revenue-pulse", "Revenue Pulse", "story", "dsp-eu", "/Finance/Reporting", ["region", "segment", "product"],
    ["revenue", "margin"], ["quarterly", "board"], "Quarterly revenue and margin by region and segment", true);
  asset("sales-cockpit", "Sales Cockpit", "dashboard", "s4-import", "/Sales", ["salesOrg", "customer", "month"],
    ["orderValue", "orderCount"], ["daily"], "Order intake of the last 13 months", true, "public");
  asset("finance-model", "Finance Model", "model", "hana-prod", "/Finance/Models", ["account", "costCenter", "period"],
    ["amount"], ["actuals"], "Actuals of the general ledger", true);
  asset("budget-2027", "Budget 2027", "planning", "hana-prod", "/Finance/Planning", ["costCenter", "period", "version"],
    ["plan", "actual"], ["budget"], "Cost center budget planning 2027", false);
  asset("marketing-leads", "Marketing Leads", "dataset", "files", "/Marketing", ["campaign", "channel"],
    ["leads"], ["csv"], "Campaign leads uploaded from the CRM export", false, "private");
  asset("legacy-kpis", "Legacy KPIs", "dashboard", "warehouse", "/Archive", ["year"], ["kpi"], [],
    "Replaced by the Sales Cockpit", false);
  ports.assets.transition(t, AssetId("legacy-kpis"), AssetAction.archive, modeler);
  return r;
}
