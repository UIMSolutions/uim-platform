sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview. */
  var KPIS = ["runningWorkspaces", "runningClusters", "activeWorkers", "runningWarehouses", "activeRuns",
    "succeededRunsLast24h", "failedRunsLast24h", "scheduledJobs", "notebooks", "tables", "availableDataProducts",
    "productionModels", "users", "lockedUsers", "warningsLast24h"];

  var LISTS = {
    workspaceStatuses: ["provisioning", "running", "stopped", "failed"],
    tiers: ["standard", "premium", "enterprise"],
    cloudProviders: ["aws", "azure", "gcp"],
    regions: ["eu-central-1", "eu-west-1", "us-east-1", "westeurope", "germanywestcentral", "europe-west3"],
    clusterStates: ["pending", "running", "restarting", "resizing", "terminating", "terminated", "error"],
    clusterTypes: ["interactive", "job", "pipeline"],
    sparkVersions: ["15.4.x-scala2.12", "16.4.x-scala2.12", "17.3.x-scala2.13", "17.3.x-photon-scala2.13"],
    nodeTypes: ["i3.xlarge", "i3.2xlarge", "m5d.xlarge", "r5d.2xlarge", "Standard_DS3_v2", "Standard_E8ds_v5", "n2-highmem-4"],
    warehouseTypes: ["classic", "pro", "serverless"],
    warehouseSizes: ["2X-Small", "X-Small", "Small", "Medium", "Large", "X-Large", "2X-Large", "3X-Large", "4X-Large"],
    warehouseStates: ["starting", "running", "stopping", "stopped"],
    languages: ["python", "scala", "r", "sql"],
    notebookFormats: ["source", "jupyter", "html", "dbc"],
    jobStatuses: ["active", "paused"],
    taskTypes: ["notebook", "spark-jar", "spark-python", "pipeline", "sql"],
    runStates: ["queued", "running", "succeeded", "failed", "timedOut", "cancelled", "skipped"],
    tableTypes: ["managed", "external", "view"],
    tableFormats: ["delta", "parquet", "csv", "json", "orc", "avro", "text"],
    dataProductStatuses: ["pending", "available", "unavailable"],
    shareModes: ["readOnly", "readWrite"],
    experimentStages: ["active", "archived"],
    modelStages: ["none", "staging", "production", "archived"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    LISTS: LISTS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (tags, columns, roles, scopes) are edited as text.
     */
    emptyForms: function () {
      return {
        workspace: { id: "", name: "", description: "", region: "eu-central-1", cloudProvider: "aws", tier: "premium",
          status: "running", url: "", storageRoot: "", credentialId: "", edit: false },
        cluster: { id: "", workspaceId: "", name: "", description: "", clusterType: "interactive",
          sparkVersion: "16.4.x-scala2.12", nodeType: "i3.xlarge", driverNodeType: "", numWorkers: 2,
          autoscaleEnabled: false, autoscaleMinWorkers: 1, autoscaleMaxWorkers: 8, autoTerminationMinutes: 120,
          photonEnabled: false, tags: "", edit: false },
        warehouse: { id: "", workspaceId: "", name: "", description: "", warehouseType: "pro", size: "Small",
          minClusters: 1, maxClusters: 1, autoStopMinutes: 45, photonEnabled: true, tags: "", edit: false },
        notebook: { id: "", workspaceId: "", path: "/Repos/", name: "", description: "", language: "python",
          format: "source", content: "", edit: false },
        job: { id: "", workspaceId: "", name: "", description: "", status: "active", taskType: "notebook",
          notebookPath: "", entryPoint: "", clusterId: "", warehouseId: "", schedule: "", timezone: "UTC",
          maxRetries: 0, retryIntervalSeconds: 60, timeoutSeconds: 0, maxConcurrentRuns: 1, parameters: "",
          emailOnFailure: "", edit: false },
        table: { id: "", workspaceId: "", catalogName: "main", schemaName: "default", tableName: "", tableType: "managed",
          format: "delta", storageLocation: "", viewDefinition: "", columns: "", comment: "", edit: false },
        dataProduct: { id: "", workspaceId: "", name: "", description: "", provider: "SAP", sourceSystem: "",
          version: "1.0.0", status: "pending", shareMode: "readOnly", targetCatalog: "sap_bdc", targetSchema: "",
          tags: "", edit: false },
        experiment: { id: "", workspaceId: "", name: "/Users/", description: "", artifactLocation: "",
          lifecycleStage: "active", tags: "", edit: false },
        model: { id: "", workspaceId: "", name: "", description: "", experimentId: "", source: "", tags: "", edit: false },
        resize: { id: "", name: "", numWorkers: 2, edit: false },
        runJob: { id: "", name: "", parameters: "", edit: false },
        version: { id: "", name: "", source: "", edit: false },
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Developer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, profile. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        workspace: "",
        runState: "",
        runJob: "",
        logSeverity: "",
        logCategory: "",
        notebook: null,
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** One entry per line (columns such as "amount DECIMAL(15,2)" contain commas). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** Path of an entity with a string key: "/Jobs('j')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
