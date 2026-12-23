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
    ["applications", "sap-icon://create-form", "applications"],
    ["webApplications", "sap-icon://internet-browser", "applications?appType=web"],
    ["mobileApplications", "sap-icon://iphone", "applications?appType=mobile"],
    ["hybridApplications", "sap-icon://responsive", "applications?appType=webAndMobile"],
    ["publishedApplications", "sap-icon://shipping-status", "applications?appStatus=published"],
    ["draftApplications", "sap-icon://document-text", "applications?appStatus=draft"],
    ["notBuiltApplications", "sap-icon://pending", "applications?appState=notBuilt"],
    ["failedApplications", "sap-icon://status-negative", "applications?appState=failed"],
    ["pages", "sap-icon://screen-split-one", "applications"],
    ["components", "sap-icon://puzzle", "components"],
    ["entities", "sap-icon://database", "applications"],
    ["incompleteConnections", "sap-icon://disconnected", "applications"],
    ["flows", "sap-icon://process", "applications"],
    ["buildsLast24h", "sap-icon://wrench", "builds"],
    ["failedBuildsLast24h", "sap-icon://error", "builds?buildStatus=failed"],
    ["deployedBuilds", "sap-icon://cloud", "builds?buildDeploy=deployed"],
    ["successRatePercent", "sap-icon://line-chart", "builds"],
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
    appTypes: ["web", "mobile", "webAndMobile"],
    appStates: ["draft", "active", "published", "archived"],
    buildStates: ["notBuilt", "succeeded", "failed"],
    pageTypes: ["blank", "list", "detail", "form", "dashboard", "login", "settings", "custom"],
    componentCategories: ["basic", "layout", "input", "display", "navigation", "media", "chart", "custom"],
    componentStates: ["active", "experimental", "deprecated"],
    entityStates: ["draft", "active", "deprecated"],
    fieldTypes: ["text", "number", "boolean", "date", "dateTime", "object", "list", "image", "file", "reference"],
    connectionTypes: ["sapBtpDestination", "odata", "restApi", "sapS4Hana", "sapSuccessFactors", "sapAriba", "sapConcur",
      "graphql", "custom"],
    connectionStates: ["pending", "connected", "disconnected", "error"],
    authMethods: ["none", "basicAuth", "oauth2", "apiKey", "sapBtpAuth", "certificate"],
    flowTriggers: ["componentEvent", "pageMount", "pageUnmount", "appLaunch", "dataChange", "timer", "custom"],
    flowStates: ["active", "inactive", "error"],
    projectRoles: ["owner", "editor", "tester", "viewer"],
    memberStates: ["active", "invited", "removed"],
    buildTargets: ["web", "ios", "android", "webAndMobile"],
    buildResults: ["succeeded", "failed"],
    deployStates: ["notDeployed", "deployed"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** Build targets an application of a type supports (domain rule supportsTarget of the backend). */
  var TARGETS = { web: ["web"], mobile: ["ios", "android"], webAndMobile: ["web", "ios", "android", "webAndMobile"] };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    /** Targets of a build for an application type; all of them if the type is unknown. */
    targetsOf: function (appType) {
      return (TARGETS[appType] || LISTS.buildTargets).slice();
    },

    /** A JSON text of the backend → array (empty if it is no list). */
    jsonList: function (value) {
      if (Array.isArray(value)) {
        return value;
      }
      try {
        var list = JSON.parse(value || "[]");
        return Array.isArray(list) ? list : [];
      } catch (e) {
        return [];
      }
    },

    /** Is the text empty or valid JSON (an object or a list)? */
    isJson: function (text) {
      var t = String(text === undefined || text === null ? "" : text).trim();
      if (!t) {
        return true;
      }
      try {
        var v = JSON.parse(t);
        return typeof v === "object" && v !== null;
      } catch (e) {
        return false;
      }
    },

    /** The rows of the field editor → the JSON text of an entity; rows without a name are dropped, "" without rows. */
    fieldsText: function (rows) {
      var fields = (rows || []).filter(function (r) { return String(r.name || "").trim(); }).map(function (r) {
        var f = Object.assign({}, r, { name: r.name.trim(), type: r.type || "text" }); // further attributes are kept
        if (!f.required) {
          delete f.required;
        }
        return f;
      });
      return fields.length ? JSON.stringify(fields) : "";
    },

    /**
     * The component tree of a page (nested lists of {component, children,
     * props}) as nodes for a sap.m.Tree: {text, info, nodes}.
     */
    treeNodes: function (tree) {
      function node(c) {
        var props = c && c.props ? c.props : {};
        return { text: (c && c.component) || "?", info: props.text || props.title || props.label || props.entity || "",
          nodes: Array.isArray(c && c.children) ? c.children.map(node) : [] };
      }
      var value = tree;
      if (typeof tree === "string") {
        try {
          value = JSON.parse(tree || "[]");
        } catch (e) {
          return [];
        }
      }
      return (Array.isArray(value) ? value : value && value.component ? [value] : []).map(node);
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
        // applications and their content (Design): JSON documents are texts
        application: { id: "", name: "", description: "", appType: "web", status: "draft", version: "1.0.0", iconUrl: "",
          defaultLanguage: "en", supportedLanguages: "en, de", themeConfig: "", globalVariables: "", edit: false },
        page: { id: "", applicationId: "", name: "", description: "", pageType: "blank", route: "", sortOrder: "",
          isStartPage: false, componentTree: "", layoutConfig: "", styleOverrides: "", pageVariables: "", edit: false },
        component: { id: "", name: "", description: "", category: "basic", status: "active", version: "1.0.0", iconUrl: "",
          previewUrl: "", properties: "", styleProperties: "", eventBindings: "", dataBindings: "", childComponents: "",
          edit: false },
        entity: { id: "", applicationId: "", name: "", description: "", status: "draft", primaryKey: "id", fields: "",
          fieldRows: [{ name: "id", type: "text", required: true }], relations: "", validationRules: "", defaultValues: "",
          indexes: "", edit: false },
        connection: { id: "", applicationId: "", name: "", description: "", connectionType: "restApi", status: "pending",
          authMethod: "none", baseUrl: "", basePath: "", destinationName: "", credentials: "", hasCredentials: false,
          headers: "", queryParams: "", responseMapping: "", edit: false },
        flow: { id: "", applicationId: "", pageId: "", name: "", description: "", trigger: "componentEvent",
          status: "active", triggerConfig: "", nodes: "", connections: "", variables: "", errorHandler: "", edit: false },
        member: { id: "", applicationId: "", userId: "", displayName: "", email: "", role: "editor", status: "active",
          permissions: "", edit: false },
        // builds (Build)
        build: { applicationId: "", appType: "", name: "", description: "", buildTarget: "web", version: "",
          buildConfig: "" },
        deploy: { id: "", name: "", deployUrl: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxApplications: "", maxBuildsPerDay: "", maxUsers: "", edit: false }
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
        // filters
        appType: "",
        appStatus: "",
        appState: "",
        compCategory: "",
        compStatus: "",
        buildStatus: "",
        buildDeploy: "",
        buildTarget: "",
        buildApp: "",
        logSeverity: "",
        logCategory: "",
        // the application page: rights of the user in the project, findings of the check, its pages (flow dialog)
        app: { id: "", canEdit: false, canBuild: false, canManage: false },
        check: { done: false, valid: false, errors: 0, warnings: 0, findings: [] },
        pageChoices: [],
        // the component tree of the selected page
        preview: { name: "", nodes: [] },
        // the build page; applications that may be built and the targets of the chosen one (build dialog)
        build: null,
        appChoices: [],
        targetChoices: [],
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

    /** Path of an entity with a string key: "/Applications('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
