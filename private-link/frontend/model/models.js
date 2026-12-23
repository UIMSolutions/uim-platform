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
    ["instances", "sap-icon://chain-link", "instances"],
    ["readyInstances", "sap-icon://sys-enter-2", "instances?instStatus=ready"],
    ["pendingInstances", "sap-icon://pending", "instances?instStatus=pending"],
    ["failedInstances", "sap-icon://error", "instances?instStatus=failed"],
    ["suspendedInstances", "sap-icon://locked", "instances?instStatus=suspended"],
    ["azureInstances", "sap-icon://cloud", "instances?instProvider=azure"],
    ["awsInstances", "sap-icon://cloud", "instances?instProvider=aws"],
    ["gcpInstances", "sap-icon://cloud", "instances?instProvider=gcp"],
    ["endpoints", "sap-icon://connected", "endpoints"],
    ["pendingEndpoints", "sap-icon://approvals", "endpoints?epStatus=pendingAcceptance"],
    ["brokenEndpoints", "sap-icon://disconnected", "endpoints?epStatus=disconnected"],
    ["activeBindings", "sap-icon://key", "bindings?bindStatus=active"],
    ["bindingsLast24h", "sap-icon://add-activity", "bindings"],
    ["availabilityPercent", "sap-icon://line-chart", "instances"],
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
    iaasProviders: ["azure", "aws", "gcp"],
    servicePlans: ["standard", "premium"],
    instanceStates: ["pending", "provisioning", "ready", "failed", "suspended"],
    endpointStates: ["pendingAcceptance", "approved", "rejected", "ready", "disconnected", "failed"],
    bindingStates: ["active", "revoked"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** Next states of an endpoint (domain rule canTransition of the backend). */
  var TRANSITIONS = {
    pendingAcceptance: ["approved", "rejected", "failed"],
    approved: ["ready", "disconnected", "failed"],
    ready: ["disconnected", "failed"],
    disconnected: ["ready", "failed"],
    rejected: ["pendingAcceptance"],
    failed: ["pendingAcceptance"]
  };

  /** Placeholders of the resource ID per provider (the backend checks the format). */
  var RESOURCE_HINTS = {
    azure: "/subscriptions/…/resourceGroups/…/providers/Microsoft.Sql/servers/orders",
    aws: "com.amazonaws.vpce.eu-central-1.vpce-svc-0123456789abcdef0",
    gcp: "projects/acme/regions/europe-west3/serviceAttachments/hana"
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    /** Next states of an endpoint ("approved" → ready, disconnected, failed); the backend has the last word. */
    nextStatuses: function (status) {
      return (TRANSITIONS[status] || []).slice();
    },

    /** The example of a resource ID for a provider. */
    resourceHint: function (provider) {
      return RESOURCE_HINTS[provider] || RESOURCE_HINTS.azure;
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
        // connectivity
        instance: { id: "", name: "", description: "", iaasProvider: "azure", resourceId: "", plan: "standard", region: "",
          subaccountId: "", labels: "", edit: false },
        endpoint: { id: "", serviceInstanceId: "", serviceInstanceName: "", name: "", description: "", requestMessage: "",
          privateIpAddress: "", hostname: "", port: "", providerEndpointId: "", edit: false },
        binding: { id: "", serviceInstanceId: "", name: "", applicationId: "", description: "", edit: false },
        // the approval workflow; number: the name of the object in the dialog title and the toast
        approve: { id: "", number: "", privateIpAddress: "", hostname: "", port: "", providerEndpointId: "", message: "" },
        reject: { id: "", number: "", message: "" },
        endpointStatus: { id: "", number: "", current: "", status: "", message: "", choices: [] },
        suspend: { id: "", number: "", reason: "" },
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
        // filters
        instProvider: "",
        instStatus: "",
        instPlan: "",
        epStatus: "",
        epInstance: "",
        bindStatus: "",
        bindInstance: "",
        logSeverity: "",
        logCategory: "",
        // the instance page and the instances of the endpoint and binding dialogs
        instance: { id: "", name: "", resolved: null },
        instanceChoices: [],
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

    /** Path of an entity with a string key: "/ServiceInstances('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
