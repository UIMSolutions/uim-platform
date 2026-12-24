sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page[:tab] or page?filter=value, see Overview.onKpiPress).
   */
  var KPIS = [
    ["appHosts", "sap-icon://it-host", "hosts"],
    ["suspendedHosts", "sap-icon://locked", "hosts?hostStatus=suspended"],
    ["apps", "sap-icon://product", "apps"],
    ["deployedApps", "sap-icon://sys-enter-2", "apps?appStatus=deployed"],
    ["draftApps", "sap-icon://request", "apps?appStatus=draft"],
    ["publicApps", "sap-icon://globe", "apps?appVisibility=public"],
    ["draftVersions", "sap-icon://edit", "apps"],
    ["deploymentsLast24h", "sap-icon://shipping-status", "deployments"],
    ["failedDeploymentsLast24h", "sap-icon://error", "deployments?depStatus=failed"],
    ["enabledRoutes", "sap-icon://journey-arrive", "routes"],
    ["brokenRoutes", "sap-icon://disconnected", "routes"],
    ["files", "sap-icon://document", "apps"],
    ["servedBytes", "sap-icon://database", "hosts"],
    ["cacheHitPercent", "sap-icon://line-chart", "overview"],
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
    hostPlans: ["app-host", "app-runtime"],
    hostStates: ["active", "suspended"],
    visibilities: ["private", "public"],
    appStates: ["draft", "deployed", "undeployed"],
    versionStates: ["draft", "active", "deprecated", "archived"],
    deploymentOperations: ["deploy", "rollback", "undeploy"],
    deploymentStates: ["succeeded", "failed"],
    authenticationTypes: ["xsuaa", "none", "basic"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** Next states of a version (domain rule canTransition of the backend). */
  var TRANSITIONS = {
    draft: ["active", "archived"],
    active: ["deprecated"],
    deprecated: ["active", "archived"],
    archived: []
  };

  /** "1.2.3-rc.1" (semantic version, the backend has the last word). */
  var SEMVER = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    /** Next states of a version ("draft" → active, archived); the backend has the last word. */
    nextStatuses: function (status) {
      return (TRANSITIONS[status] || []).slice();
    },

    /** Is the text a semantic version ("1.0.0", "2.1.0-rc.1")? */
    isVersionCode: function (text) {
      return SEMVER.test(String(text || "").trim());
    },

    /** The next minor version of a version code: "1.2.3" → "1.3.0" (the suggestion of a copy). */
    nextVersionCode: function (code) {
      var m = SEMVER.exec(String(code || "").trim());
      return m ? m[1] + "." + (Number(m[2]) + 1) + ".0" : "1.0.0";
    },

    /** Does the file name look like a ZIP archive? */
    isArchive: function (name) {
      return /\.zip$/i.test(String(name || ""));
    },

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
        // repository
        host: { id: "", name: "", description: "", plan: "app-host", sizeLimitMb: "100", subaccountId: "", labels: "",
          edit: false },
        app: { id: "", appHostId: "", name: "", title: "", description: "", cloudService: "", visibility: "private",
          labels: "", edit: false },
        version: { id: "", appId: "", appName: "", versionCode: "1.0.0", description: "", entryPoint: "index.html", edit: false },
        route: { id: "", name: "", description: "", source: "/", appId: "", target: "/", authenticationType: "xsuaa",
          cacheControl: "", csrfProtection: true, priority: "0", enabled: true, edit: false },
        // actions; number: the name of the object in the dialog title and the toast
        deploy: { id: "", number: "", versionId: "", versionCode: "", message: "", choices: [] },
        undeploy: { id: "", number: "", message: "" },
        copyVersion: { id: "", number: "", versionCode: "" },
        suspend: { id: "", number: "", reason: "" },
        upload: { versionId: "", number: "", path: "", root: "", fileName: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxAppHosts: "", maxApps: "", maxUsers: "", edit: false }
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
        // filters
        hostStatus: "",
        hostPlan: "",
        appStatus: "",
        appVisibility: "",
        appHost: "",
        depStatus: "",
        depOperation: "",
        routeApp: "",
        logSeverity: "",
        logCategory: "",
        // the application page, the choices of the dialogs and the route tester
        app: { id: "", name: "", versionId: "", versionCode: "" },
        hostChoices: [],
        appChoices: [],
        resolve: { path: "", result: null },
        cache: {},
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

    /** Path of an entity with a string key: "/Apps('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
