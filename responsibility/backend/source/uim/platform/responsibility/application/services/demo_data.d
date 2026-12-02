/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant: a running analytics workspace and a
/// stopped sandbox, clusters and SQL warehouses, notebooks, jobs with runs
/// in every state, Unity Catalog tables, SAP BDC data products, an MLflow
/// experiment and registered models — created through the driving ports, so
/// every business rule applies.
module uim.platform.responsibility.application.services.demo_data;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(RspPorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.workspaces.list(t, system).length > 0)
    throw RspException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  // ── workspaces ──────────────────────────────────────────────────────────
  void workspace(string id, string name, string region, string cloud, string tier, string root) {
    WorkspaceInput i;
    i.name = name;
    i.description = name ~ " (" ~ region ~ ")";
    i.region = region;
    i.cloudProvider = cloud;
    i.tier = tier;
    i.storageRoot = root;
    i.credentialId = id ~ "-credential";
    ports.workspaces.create(createCommand(t, system, id, i));
    r.workspaces++;
  }

  workspace("analytics", "Analytics", "eu-central-1", "aws", "premium", "s3://uim-analytics-root/workspace");
  workspace("sandbox", "Sandbox", "westeurope", "azure", "standard", "abfss://root@uimsandbox.dfs.core.windows.net/");

  // ── compute ─────────────────────────────────────────────────────────────
  void cluster(string ws, string id, string name, string type, string node, int workers, bool autoscale, int minW,
    int maxW, bool photon, string[] tags, bool start) {
    ClusterInput i;
    i.workspaceId = ws;
    i.name = name;
    i.clusterType = type;
    i.nodeType = node;
    i.numWorkers = workers;
    i.autoscaleEnabled = autoscale;
    i.autoscaleMinWorkers = minW;
    i.autoscaleMaxWorkers = maxW;
    i.photonEnabled = photon;
    i.sparkVersion = photon ? "17.3.x-photon-scala2.13" : "16.4.x-scala2.12";
    i.tags = tags;
    ports.clusters.create(createCommand(t, system, id, i));
    if (start)
      ports.clusters.start(t, ClusterId(id), system);
    r.clusters++;
  }

  cluster("analytics", "etl-cluster", "ETL cluster", "job", "i3.2xlarge", 4, true, 2, 8, true, ["team=data-eng"], true);
  cluster("analytics", "shared-bi", "Shared BI cluster", "interactive", "m5d.xlarge", 2, false, 1, 8, false,
    ["team=bi"], true);
  cluster("analytics", "ml-cluster", "ML training cluster", "interactive", "r5d.2xlarge", 6, false, 1, 8, false,
    ["team=data-science", "gpu=false"], false);
  cluster("sandbox", "sandbox-cluster", "Sandbox cluster", "interactive", "Standard_DS3_v2", 1, false, 1, 8, false, [], false);
  ports.workspaces.setStatus(t, WorkspaceId("sandbox"), "stopped", system);

  void warehouse(string id, string name, string type, string size, int maxClusters, int autoStop, bool start) {
    WarehouseInput i;
    i.workspaceId = "analytics";
    i.name = name;
    i.warehouseType = type;
    i.size = size;
    i.maxClusters = maxClusters;
    i.autoStopMinutes = autoStop;
    ports.warehouses.create(createCommand(t, system, id, i));
    if (start)
      ports.warehouses.start(t, SqlWarehouseId(id), system);
    r.warehouses++;
  }

  warehouse("bi-warehouse", "BI warehouse", "pro", "Medium", 3, 45, true);
  warehouse("serverless-adhoc", "Serverless ad-hoc", "serverless", "Small", 1, 10, false);

  // ── notebooks ───────────────────────────────────────────────────────────
  void notebook(string id, string path, string language, string description, string content) {
    NotebookInput i;
    i.workspaceId = "analytics";
    i.path = path;
    i.language = language;
    i.description = description;
    i.content = content;
    ports.notebooks.create(createCommand(t, system, id, i));
    r.notebooks++;
  }

  notebook("ingest-orders", "/Repos/etl/ingest_orders", "python", "Load the SAP sales orders into the bronze layer",
    "orders = spark.read.table(\"sap_bdc.sales_orders.orders\")\norders.write.mode(\"append\").saveAsTable(\"main.sales.orders\")\n");
  notebook("aggregate-sales", "/Repos/etl/aggregate_sales", "sql", "Daily revenue per sales organization",
    "CREATE OR REPLACE TABLE main.sales.daily_revenue AS\nSELECT order_date, sales_org, SUM(net_amount) AS revenue\nFROM main.sales.orders GROUP BY ALL;\n");
  notebook("churn-training", "/Users/ada/churn_training", "python", "Train the customer churn classifier",
    "import mlflow\nmlflow.set_experiment(\"/Users/ada/churn\")\nwith mlflow.start_run():\n    mlflow.log_metric(\"auc\", 0.91)\n");

  // ── jobs and runs ───────────────────────────────────────────────────────
  void job(string id, string name, string taskType, string notebookPath, string entryPoint, string clusterId,
    string warehouseId, string schedule, int maxRetries, int maxConcurrent, string status = "active") {
    JobInput i;
    i.workspaceId = "analytics";
    i.name = name;
    i.taskType = taskType;
    i.notebookPath = notebookPath;
    i.entryPoint = entryPoint;
    i.clusterId = clusterId;
    i.warehouseId = warehouseId;
    i.schedule = schedule;
    i.maxRetries = maxRetries;
    i.maxConcurrentRuns = maxConcurrent;
    i.timeoutSeconds = 3600;
    i.emailOnFailure = "data-eng@example.com";
    i.status = status;
    ports.jobs.create(createCommand(t, system, id, i));
    r.jobs++;
  }

  job("nightly-ingest", "Nightly order ingestion", "notebook", "/Repos/etl/ingest_orders", "", "etl-cluster", "",
    "0 0 2 * * ?", 2, 1);
  job("daily-sales-report", "Daily sales report", "sql", "", "SELECT * FROM main.sales.daily_revenue", "",
    "bi-warehouse", "0 30 6 * * ?", 0, 1);
  job("churn-retraining", "Weekly churn retraining", "notebook", "/Users/ada/churn_training", "", "", "", "0 0 3 ? * MON",
    1, 1, "paused");

  JobRun runJob(string jobId) {
    r.runs++;
    return ports.jobs.run(t, JobId(jobId), "", system);
  }

  void report(JobRun x, string state, string message = "") {
    ports.runs.setState(t, x.id, state, message, system);
  }

  report(runJob("nightly-ingest"), "succeeded");
  auto failed = runJob("nightly-ingest");
  report(failed, "failed", "AnalysisException: table main.sales.orders is locked");
  ports.runs.retry(t, failed.id, system); // attempt 2, running
  r.runs++;
  runJob("nightly-ingest"); // queued: one run at a time
  report(runJob("daily-sales-report"), "succeeded");

  // ── data ────────────────────────────────────────────────────────────────
  void table(string id, string schema, string name, string type, string format, string location, string view,
    string[] columns, string comment) {
    TableInput i;
    i.workspaceId = "analytics";
    i.catalogName = "main";
    i.schemaName = schema;
    i.tableName = name;
    i.tableType = type;
    i.format = format;
    i.storageLocation = location;
    i.viewDefinition = view;
    i.columns = columns;
    i.comment = comment;
    ports.tables.create(createCommand(t, system, id, i));
    r.tables++;
  }

  table("sales-orders", "sales", "orders", "managed", "delta", "", "", [
      "order_id BIGINT", "order_date DATE", "sales_org STRING", "customer_id BIGINT", "net_amount DECIMAL(15,2)"
    ], "Sales orders (bronze) from SAP S/4HANA");
  table("sales-customers", "sales", "customers", "managed", "delta", "", "", [
      "customer_id BIGINT", "name STRING", "country STRING"
    ], "Customer master data");
  table("raw-clickstream", "raw", "clickstream", "external", "parquet", "s3://uim-lake/raw/clickstream/", "", [
      "event_time TIMESTAMP", "session_id STRING", "url STRING"
    ], "Web shop clickstream (external)");
  table("daily-revenue", "sales", "daily_revenue_v", "view", "delta", "",
    "SELECT order_date, sales_org, SUM(net_amount) AS revenue FROM main.sales.orders GROUP BY ALL", [], "Daily revenue");

  void product(string id, string name, string provider, string source, string schema, bool sync) {
    DataProductInput i;
    i.workspaceId = "analytics";
    i.name = name;
    i.description = name ~ " shared from " ~ provider;
    i.provider = provider;
    i.sourceSystem = source;
    i.targetSchema = schema;
    i.tags = ["bdc", "sap"];
    ports.dataProducts.create(createCommand(t, system, id, i));
    if (sync)
      ports.dataProducts.sync(t, DataProductId(id), system);
    r.dataProducts++;
  }

  product("sap-sales-orders", "Sales Orders", "SAP S/4HANA Cloud", "S4H-100", "sales_orders", true);
  product("sap-cost-centers", "Cost Centers", "SAP S/4HANA Cloud", "S4H-100", "cost_centers", true);
  product("sap-workforce", "Workforce", "SAP SuccessFactors", "SFSF-EU10", "workforce", false);

  // ── machine learning ────────────────────────────────────────────────────
  ExperimentInput x;
  x.workspaceId = "analytics";
  x.name = "/Users/ada/churn";
  x.description = "Customer churn prediction";
  x.tags = ["use-case=churn"];
  ports.experiments.create(createCommand(t, system, "churn", x));
  r.experiments++;

  void model(string id, string name, string experiment, string source, string[] stages...) {
    ModelInput i;
    i.workspaceId = "analytics";
    i.name = name;
    i.description = name.replace("_", " ");
    i.experimentId = experiment;
    i.source = source;
    ports.models.create(createCommand(t, system, id, i));
    foreach (s; stages)
      ports.models.transitionStage(t, MlModelId(id), s, system);
    r.models++;
  }

  model("churn-classifier", "churn_classifier", "churn", "runs:/5f2c1e/model", "staging", "production");
  model("demand-forecast", "demand_forecast", "", "dbfs:/models/demand_forecast/1", "staging");
  return r;
}
