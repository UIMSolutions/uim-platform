sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview (without the admin figures). */
  var KPIS = ["activeInstances", "pendingInstances", "stoppedInstances", "failedInstances", "provisionedMemoryMb",
    "hitRatePercent", "cacheEntries", "activeBindings", "expiringBindings", "completedBackups", "failedBackups",
    "availablePlans"];

  /** KPIs only administrators see (the backend counts users and the audit log). */
  var ADMIN_KPIS = ["users", "lockedUsers", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend). */
  var LISTS = {
    planTiers: ["free", "basic", "standard", "premium"],
    planStatuses: ["available", "deprecated"],
    hyperscalers: ["aws", "azure", "gcp", "alicloud"],
    redisVersions: ["6.2", "7.0", "7.2"],
    instanceStatuses: ["provisioning", "active", "updating", "stopped", "failed", "deleting", "deleted"],
    maxMemoryPolicies: ["noeviction", "allkeys-lru", "volatile-lru", "allkeys-lfu", "volatile-lfu", "allkeys-random",
      "volatile-random", "volatile-ttl"],
    persistenceModes: ["none", "rdb", "aof", "rdb-aof"],
    bindingStatuses: ["active", "revoked"],
    accessActions: ["allow", "deny"],
    ruleStatuses: ["active", "inactive"],
    backupStatuses: ["requested", "running", "completed", "failed"],
    entryTypes: ["string", "hash", "list", "set", "zset", "stream"]
  };

  /**
   * Status networks of the backend (domain/services/transitions.d): status
   * action → current status → allowed next statuses. The status dialog offers
   * only these; the backend checks them again (and the scopes: deleting an
   * instance needs Provision).
   */
  var TRANSITIONS = {
    SetPlanStatus: {
      available: ["deprecated"], deprecated: ["available"]
    },
    SetInstanceStatus: {
      provisioning: ["active", "failed"], active: ["updating", "stopped", "deleting"], updating: ["active", "failed"],
      stopped: ["active", "deleting"], failed: ["provisioning", "deleting"], deleting: ["deleted"]
    },
    SetBackupStatus: {
      requested: ["running", "failed"], running: ["completed", "failed"]
    }
  };

  /** Status actions that take a note (the status message of the entity). */
  var WITH_MESSAGE = ["SetInstanceStatus", "SetBackupStatus"];

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    TRANSITIONS: TRANSITIONS,
    WITH_MESSAGE: WITH_MESSAGE,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (hyperscalers, roles, scopes) are edited as text; numbers as
     * texts of the inputs. An empty number leaves the default to the backend
     * (instances: 0 = the limit of the plan).
     */
    emptyForms: function () {
      return {
        plan: { id: "", name: "", description: "", code: "", tier: "standard", status: "available",
          hyperscalers: "aws, azure, gcp", memoryMb: "1024", maxConnections: "1000", maxBindings: "20",
          haSupported: false, persistenceSupported: false, backupRetentionDays: "7", edit: false },
        instance: { id: "", name: "", description: "", planId: "", hyperscaler: "aws", region: "", redisVersion: "7.2",
          memoryMb: "", maxConnections: "", haEnabled: false, tlsEnabled: true, persistenceMode: "none",
          maxMemoryPolicy: "volatile-lru", timeoutSeconds: "", notifyKeyspaceEvents: false, backupEnabled: false,
          backupIntervalHours: "24", backupRetentionDays: "7", edit: false },
        binding: { id: "", instanceId: "", name: "", appName: "", description: "", expiresAt: "", edit: false },
        accessRule: { id: "", instanceId: "", cidr: "", action: "allow", priority: "100", description: "",
          status: "active", edit: false },
        backup: { id: "", instanceId: "", description: "", edit: false },
        cacheEntry: { id: "", instanceId: "", key: "", entryType: "string", value: "", ttlSeconds: "", edit: false },
        // action dialogs
        status: { action: "", id: "", number: "", current: "", status: "", message: "", targets: [] },
        checkAccess: { instanceId: "", address: "", result: null },
        // identity and access management
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** Allowed next statuses of a status action (empty for final or unknown statuses). */
    targets: function (action, status) {
      return ((TRANSITIONS[action] || {})[status] || []).slice();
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
        planStatus: "",
        instanceStatus: "",
        instancePlan: "",
        instanceHyperscaler: "",
        bindingStatus: "",
        bindingInstance: "",
        ruleInstance: "",
        keyInstance: "",
        keyType: "",
        backupStatus: "",
        backupInstance: "",
        logSeverity: "",
        logCategory: "",
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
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

    /** A number input: "1,5" / "1.5" → 1.5; "" → undefined (left to the backend); NaN → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim().replace(",", ".");
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** Path of an entity with a string key: "/ServicePlans('trial')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
