sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page or page?table=status, see Overview.onKpiPress).
   */
  var KPIS = [
    ["instances", "sap-icon://product", "instances"],
    ["readyInstances", "sap-icon://sys-enter-2", "instances?instances=created"],
    ["pendingInstances", "sap-icon://pending", "operations?operations=inProgress"],
    ["failedInstances", "sap-icon://error", "instances?instances=failed"],
    ["bindings", "sap-icon://chain-link", "bindings"],
    ["availableOfferings", "sap-icon://course-book", "catalog"],
    ["plans", "sap-icon://money-bills", "catalog"],
    ["activeBrokers", "sap-icon://connected", "brokers"],
    ["failedBrokers", "sap-icon://disconnected", "brokers"],
    ["activePlatforms", "sap-icon://it-host", "platforms"],
    ["runningOperations", "sap-icon://synchronize", "operations?operations=inProgress"],
    ["failedOperations", "sap-icon://alert", "operations?operations=failed"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/). */
  var LISTS = {
    platformTypes: ["cloudFoundry", "kubernetes", "kyma", "neo", "other"],
    platformStates: ["active", "inactive", "suspended"],
    brokerStates: ["active", "inactive"],
    // filters: "" = all
    instanceStates: ["", "creating", "created", "updating", "deleting", "failed", "orphaned"],
    operationStates: ["", "pending", "inProgress", "succeeded", "failed"]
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
     * Empty forms of the dialogs (the keys of model/dialogs). The roles of a
     * user and the scopes of a role are edited as text "a, b". Passwords are
     * write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // services; number: the name of the object in the dialog title and the toast
        instance: { id: "", name: "", offeringId: "", planId: "", platformId: "", parameters: "", shared: false, usable: true,
          edit: false },
        binding: { id: "", name: "", instanceId: "", parameters: "", edit: false },
        label: { id: "", resourceType: "serviceInstance", resourceId: "", key: "", value: "", edit: false },
        broker: { id: "", name: "", brokerUrl: "", description: "", credentials: "", hasCredentials: false, status: "active",
          edit: false },
        platform: { id: "", name: "", type: "cloudFoundry", region: "", subaccountId: "", description: "", credentials: "",
          hasCredentials: false, status: "active", edit: false },
        failOperation: { id: "", number: "", errorMessage: "" },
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
        // status filters and search terms of the tables ({instances: "failed"})
        filter: { instances: "", operations: "" },
        query: {},
        logSeverity: "",
        logCategory: "",
        // the selects of the dialogs
        choices: { offerings: [], allPlans: [], plans: [], platforms: [], instances: [] },
        stats: {},
        kpis: [],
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
