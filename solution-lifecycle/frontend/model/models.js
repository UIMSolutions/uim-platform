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
    ["deployedSolutions", "sap-icon://sys-enter-2", "solutions?solStatus=deployed"],
    ["busySolutions", "sap-icon://process", "solutions?solBusy=true"],
    ["failedSolutions", "sap-icon://error", "solutions?solStatus=failed"],
    ["updatesAvailable", "sap-icon://upload", "solutions?solUpdate=true"],
    ["providedSolutions", "sap-icon://share-2", "solutions?solType=provided"],
    ["modules", "sap-icon://puzzle", "solutions"],
    ["archives", "sap-icon://attachment-zip-file", "archives"],
    ["activeSubscriptions", "sap-icon://chain-link", "subscriptions?subStatus=subscribed"],
    ["runningOperations", "sap-icon://media-play", "operations?opActive=true"],
    ["operationsLast24h", "sap-icon://history", "operations"],
    ["finishedLast24h", "sap-icon://accept", "operations?opStatus=finished"],
    ["failedLast24h", "sap-icon://alert", "operations?opStatus=failed"],
    ["successPercent", "sap-icon://line-chart", "operations"],
    ["avgDurationSeconds", "sap-icon://fob-watch", "operations?opStatus=finished"],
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
    solutionTypes: ["standard", "provided"],
    solutionStates: ["deployed", "deploying", "updating", "deleting", "failed"],
    operationTypes: ["deploy", "update", "undeploy", "subscribe", "unsubscribe"],
    operationStates: ["queued", "running", "finished", "failed", "aborted"],
    subscriptionStates: ["subscribed", "subscribing", "unsubscribing", "failed"],
    platforms: ["CF", "KYMA", "NEO", "ABAP"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    /** The modules of a solution or archive from their JSON text; [] for anything else. */
    modules: function (text) {
      try {
        var rows = JSON.parse(text || "[]");
        return Array.isArray(rows) ? rows : [];
      } catch (e) {
        return [];
      }
    },

    /** Facts of a deployment descriptor (mtad as JSON): id, version, description; null if it is no JSON object. */
    descriptorFacts: function (text) {
      try {
        var d = JSON.parse(text);
        return d && typeof d === "object" && !Array.isArray(d)
          ? { mtaId: d.ID || "", mtaVersion: String(d.version || ""), description: d.description || "" } : null;
      } catch (e) {
        return null;
      }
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
        // archive: its content is fixed after the upload
        archive: { id: "", fileName: "", mtaId: "", mtaVersion: "", description: "", namespace: "", fileSizeBytes: "",
          checksum: "", descriptor: "", targetPlatforms: "CF", edit: false },
        // lifecycle of a solution; number: the name in the dialog and the toast
        deploy: { number: "", archiveId: "", solutionType: "standard", spaceId: "", extensionDescriptor: "" },
        update: { id: "", number: "", current: "", archiveId: "", extensionDescriptor: "" },
        subscribe: { number: "", providerTenantId: "", providerMtaId: "", providerSpaceId: "", mtaVersion: "",
          extensionDescriptor: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxSolutions: "", maxSubscriptions: "", maxUsers: "", edit: false }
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
        solStatus: "",
        solType: "",
        solBusy: "",
        solUpdate: "",
        opStatus: "",
        opType: "",
        opActive: "",
        subStatus: "",
        logSeverity: "",
        logCategory: "",
        // the solution page and the choices of the deploy and update dialogs
        solution: { id: "", modules: [] },
        archiveChoices: [],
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

    /** Path of an entity with a string key: "/MtaArchives('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
