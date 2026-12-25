sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page, page:tab or page?filter=value&…, see Overview.onKpiPress).
   */
  var KPIS = [
    ["activeInstances", "sap-icon://database", "instances?status=active"],
    ["provisioningInstances", "sap-icon://pending", "instances?status=provisioning"],
    ["stoppedInstances", "sap-icon://stop", "instances?status=stopped"],
    ["failedInstances", "sap-icon://error", "instances?status=failed"],
    ["memoryGb", "sap-icon://it-system", "instances?status=active"],
    ["storageGb", "sap-icon://it-host", "instances"],
    ["unprotectedInstances", "sap-icon://alert", "instances?status=active&backupEnabled=false"],
    ["failedBackups", "sap-icon://decline", "backupPolicies?status=failed"],
    ["overdueBackups", "sap-icon://history", "backupPolicies?overdue=true"],
    ["upcomingMaintenance", "sap-icon://wrench", "maintenanceWindows?upcoming=true"],
    ["activeBindings", "sap-icon://connected", "bindings?status=active"],
    ["expiringBindings", "sap-icon://future", "bindings?expiring=true"],
    ["databaseUsers", "sap-icon://person-placeholder", "databaseUsers"],
    ["lockedDatabaseUsers", "sap-icon://locked", "databaseUsers?status=locked"],
    ["extensions", "sap-icon://puzzle", "extensions"],
    ["failedExtensions", "sap-icon://error", "extensions?status=failed"],
    ["changesLast24h", "sap-icon://edit", "notifications"]
  ];

  /** KPIs only administrators see (the backend counts users, tenants and the audit log). */
  var ADMIN_KPIS = [
    ["users", "sap-icon://employee", "admin:users"],
    ["lockedUsers", "sap-icon://locked", "admin:users"],
    ["roles", "sap-icon://role", "admin:roles"],
    ["tenants", "sap-icon://building", "admin:tenants"],
    ["logWarningsLast24h", "sap-icon://message-warning", "admin:logs"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/). */
  var LISTS = {
    instanceStates: ["provisioning", "active", "updating", "stopped", "failed"],
    bindingStates: ["active", "expired", "revoked", "failed"],
    databaseUserStates: ["active", "inactive", "locked"],
    extensionStates: ["enabled", "disabled", "failed"],
    backupStates: ["enabled", "disabled", "running", "succeeded", "failed"],
    maintenanceStates: ["scheduled", "in_progress", "completed", "cancelled"],
    tiers: ["standard", "premium"],
    hyperscalers: ["aws", "azure", "gcp", "alicloud"],
    engineVersions: ["13", "14", "15", "16", "17"],
    sslModes: ["disable", "allow", "prefer", "require", "verify-ca", "verify-full"],
    databaseRoles: ["readonly", "readwrite", "admin", "replication"],
    weekdays: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"],
    auditLogLevels: ["DDL", "DML", "ROLE", "READ", "WRITE", "FUNCTION", "MISC"],
    // proposals only: other regions and extensions are accepted
    regions: ["eu-central-1", "eu-west-1", "us-east-1", "us-west-2", "ap-southeast-1", "westeurope", "eastus2",
      "europe-west3", "us-central1"],
    extensionNames: ["pg_stat_statements", "pg_trgm", "pgcrypto", "postgis", "uuid-ossp", "vector", "hstore", "pgaudit"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /**
   * The lists of the service: route → entity set, table (fragment and id),
   * filters (the first empty value of each is "all"). What belongs to an
   * instance has an instanceId and a tab on the instance page.
   */
  var RESOURCES = {
    instances: { set: "Instances", table: "instancesTable", filters: { planId: "", hyperscaler: "", status: "", backupEnabled: "" } },
    bindings: { set: "Bindings", table: "bindingsTable", filters: { instanceId: "", status: "", expiring: "" } },
    databaseUsers: { set: "DatabaseUsers", table: "databaseUsersTable", filters: { instanceId: "", status: "" } },
    extensions: { set: "Extensions", table: "extensionsTable", filters: { instanceId: "", status: "" } },
    backupPolicies: { set: "BackupPolicies", table: "backupPoliciesTable", filters: { instanceId: "", status: "", overdue: "" } },
    maintenanceWindows: { set: "MaintenanceWindows", table: "maintenanceWindowsTable",
      filters: { instanceId: "", status: "", upcoming: "" } },
    configurations: { set: "Configurations", table: "configurationsTable", filters: { instanceId: "" } },
    plans: { set: "Plans", table: "plansTable", filters: { tier: "" } }
  };

  /** Search hit / notification type → list (route) of the resource. */
  var TYPES = { plan: "plans", instance: "instances", binding: "bindings", databaseUser: "databaseUsers",
    extension: "extensions", backupPolicy: "backupPolicies", maintenanceWindow: "maintenanceWindows",
    configuration: "configurations" };

  function emptyFilters() {
    var result = {};
    Object.keys(RESOURCES).forEach(function (k) { result[k] = Object.assign({}, RESOURCES[k].filters); });
    return result;
  }

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    RESOURCES: RESOURCES,
    TYPES: TYPES,
    emptyFilters: emptyFilters,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). The roles of a
     * user and the scopes of a role are edited as text "a, b". Passwords are
     * write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // numbers are edited as text; instanceName: shown on edit (the instance is fixed)
        plan: { id: "", name: "", description: "", tier: "standard", memoryGb: "64", storageGb: "4096", maxConnections: "500",
          multiAzSupported: false, available: true, pricingUnit: "", edit: false },
        instance: { id: "", name: "", description: "", planId: "standard", hyperscaler: "aws", region: "", engineVersion: "16",
          memoryGb: "4", storageGb: "20", host: "", port: "5432", dbName: "postgres", sslEnabled: true, multiAz: false,
          edit: false },
        // expiry: the day of expiresAt in the date picker
        binding: { id: "", instanceId: "", instanceName: "", appId: "", name: "", sslMode: "require", expiresAt: "", expiry: "",
          edit: false },
        databaseUser: { id: "", instanceId: "", instanceName: "", username: "", roles: "readonly", edit: false },
        extension: { id: "", instanceId: "", instanceName: "", extensionName: "", extensionVersion: "", schema: "public",
          edit: false },
        backupPolicy: { id: "", instanceId: "", instanceName: "", backupWindow: "", retentionPeriod: "7", backupLocation: "",
          edit: false },
        maintenanceWindow: { id: "", instanceId: "", instanceName: "", dayOfWeek: "Sunday", startHourUtc: "2",
          durationHours: "1", autoMinorVersionUpgrade: true, edit: false },
        configuration: { id: "", instanceId: "", instanceName: "", maxConnections: "100", workMem: "4096",
          sharedBuffersMb: "128", locale: "en_US", auditLogLevels: "", edit: false },
        // operations; number: the name of the row in the dialog and the toast
        activateInstance: { id: "", number: "", host: "" },
        runBackup: { id: "", number: "", errorMessage: "" },
        connection: { id: "", number: "", host: "", port: "", dbName: "", username: "", sslMode: "", uri: "" },
        state: { id: "", number: "", set: "", current: "", status: "", choices: [], edit: true },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxInstances: "", maxBindings: "", maxUsers: "", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        routeArgs: {},
        // filters of the lists (route → {property: value}) and of the audit log
        filters: emptyFilters(),
        logSeverity: "",
        logCategory: "",
        // the instance of the instance page ("" elsewhere) and the choices of the filters and dialogs
        instanceId: "",
        instanceChoices: [],
        planChoices: [],
        // header
        search: { term: "", hits: [], busy: false },
        notifications: { items: [], unread: 0, loaded: false, error: "" },
        version: "",
        // user menu
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        settings: {},
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** One value per line (values may contain commas). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** A number input: "" → undefined (left to the backend); "250" → 250; anything else → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim();
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** Path of an entity with a string key: "/Instances('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
