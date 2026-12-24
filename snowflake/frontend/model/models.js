sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page, page:tab or page?filter=value, see Overview.onKpiPress).
   */
  var KPIS = [
    ["activeAccounts", "sap-icon://cloud", "accounts?status=active"],
    ["pendingAccounts", "sap-icon://pending", "accounts?status=pending"],
    ["suspendedAccounts", "sap-icon://locked", "accounts?status=suspended"],
    ["runningWarehouses", "sap-icon://media-play", "warehouses?status=started"],
    ["creditsPerHour", "sap-icon://lead-outdated", "warehouses?status=started"],
    ["alwaysOnWarehouses", "sap-icon://alert", "warehouses?autoSuspend=0"],
    ["activeConnectors", "sap-icon://connected", "connectors?status=active"],
    ["connectorErrors", "sap-icon://disconnected", "connectors?status=error"],
    ["activeShares", "sap-icon://share-2", "shares?status=active"],
    ["shareErrors", "sap-icon://error", "shares?status=error"],
    ["staleShares", "sap-icon://history", "shares?stale=true"],
    ["sharedTables", "sap-icon://table-view", "shares"],
    ["databases", "sap-icon://database", "databases"],
    ["droppedDatabases", "sap-icon://delete", "databases?status=dropped"],
    ["openRequests", "sap-icon://request", "requests?status=pending"],
    ["failedRequests", "sap-icon://decline", "requests?status=failed"],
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
    accountStates: ["pending", "processing", "active", "inactive", "failed", "suspended"],
    connectorStates: ["pending", "enrolling", "active", "error", "revoked"],
    warehouseStates: ["started", "suspended", "resizing", "starting", "stopping"],
    warehouseSizes: ["X-Small", "Small", "Medium", "Large", "X-Large", "2X-Large", "3X-Large", "4X-Large", "5X-Large",
      "6X-Large"],
    databaseStates: ["active", "inactive", "dropped"],
    shareStates: ["pending", "sharing", "active", "syncing", "error", "revoked"],
    requestStates: ["pending", "processing", "completed", "failed", "cancelled"],
    privileges: ["USAGE", "SELECT", "INSERT", "UPDATE", "DELETE", "CREATE TABLE", "CREATE SCHEMA", "MONITOR", "OPERATE",
      "MODIFY"],
    // proposals only: any region text is accepted
    regions: ["aws-eu-central-1", "aws-eu-west-1", "aws-us-east-1", "aws-us-west-2", "aws-ap-southeast-1",
      "azure-westeurope", "azure-eastus2", "gcp-europe-west4", "gcp-us-central1"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /**
   * The lists of the service: route → entity set, table (fragment and id),
   * filters (the first empty value of each is "all"). What lives in an
   * account has an accountId and a tab on the account page.
   */
  var RESOURCES = {
    accounts: { set: "Accounts", table: "accountsTable", filters: { status: "" } },
    connectors: { set: "Connectors", table: "connectorsTable", filters: { accountId: "", status: "" } },
    warehouses: { set: "Warehouses", table: "warehousesTable", filters: { accountId: "", status: "", size: "", autoSuspend: "" } },
    databases: { set: "Databases", table: "databasesTable", filters: { accountId: "", status: "" } },
    shares: { set: "Shares", table: "sharesTable", filters: { accountId: "", status: "", stale: "" } },
    snowflakeRoles: { set: "SnowflakeRoles", table: "snowflakeRolesTable", filters: { accountId: "", active: "" } },
    requests: { set: "ProvisioningRequests", table: "requestsTable", filters: { status: "" } }
  };

  /** Search hit / notification type → list (route) of the resource. */
  var TYPES = { account: "accounts", connector: "connectors", warehouse: "warehouses", database: "databases",
    share: "shares", snowflakeRole: "snowflakeRoles", request: "requests" };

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
        // accounts and what lives in them; accountName: shown on edit (the account is fixed)
        account: { id: "", name: "", region: "", adminEmail: "", adminFirstName: "", adminLastName: "",
          entitlementSystemId: "", organizationUrl: "", activationUrl: "", metadata: "", edit: false },
        connector: { id: "", accountId: "", accountName: "", name: "", description: "", invitationLink: "", bdcTenantId: "",
          metadata: "", edit: false },
        warehouse: { id: "", accountId: "", accountName: "", name: "", comment: "", size: "X-Small", autoSuspend: "300",
          autoResume: true, metadata: "", edit: false },
        database: { id: "", accountId: "", accountName: "", name: "", comment: "", retentionDays: "1", metadata: "",
          edit: false },
        share: { id: "", accountId: "", accountName: "", connectorId: "", dataProductId: "", shareName: "", comment: "",
          tableCount: "0", metadata: "", edit: false },
        snowflakeRole: { id: "", accountId: "", accountName: "", name: "", description: "", privileges: "USAGE, SELECT",
          active: true, edit: false },
        request: { id: "", accountName: "", region: "", adminEmail: "", adminFirstName: "", adminLastName: "",
          metadata: "", edit: false },
        // operations; number: the name of the row in the dialog and the toast
        activateAccount: { id: "", number: "", organizationUrl: "", activationUrl: "" },
        enroll: { id: "", number: "", bdcTenantId: "" },
        complete: { id: "", number: "", resultAccountId: "" },
        fail: { id: "", number: "", errorMessage: "" },
        state: { id: "", number: "", set: "", current: "", status: "", choices: [], edit: true },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxAccounts: "", maxWarehouses: "", maxUsers: "", edit: false }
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
        // the account of the account page ("" elsewhere) and the choices of the filters and dialogs
        accountId: "",
        accountChoices: [],
        connectorChoices: [],
        completeChoices: [],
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

    /** Path of an entity with a string key: "/Accounts('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
