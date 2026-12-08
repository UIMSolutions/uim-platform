sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview (without the admin figures). */
  var KPIS = ["instances", "productionInstances", "flags", "enabledFlags", "disabledFlags", "archivedFlags",
    "temporaryFlags", "expiredFlags", "unusedFlags", "rules", "evaluations", "changesLast24h"];

  /** KPIs only administrators see (the backend counts users and the audit log). */
  var ADMIN_KPIS = ["users", "lockedUsers", "roles", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/flags.d). */
  var LISTS = {
    environments: ["development", "test", "staging", "production"],
    flagTypes: ["boolean", "string", "number", "json"],
    flagStates: ["enabled", "disabled", "archived"],
    ruleTypes: ["identifiers", "percentage", "attribute"],
    operators: ["equals", "notEquals", "in", "notIn", "contains", "startsWith", "endsWith", "greaterThan", "lessThan"],
    reasons: ["rule", "default", "off", "archived", "notFound"]
  };

  /** Operators that take several values (the others compare with the first). */
  var MULTI_VALUE = ["in", "notIn"];

  /** Default variations of a new flag per type (the backend fills them in as well). */
  var DEFAULT_VARIATIONS = {
    boolean: ["true", "false"],
    string: ["a", "b"],
    number: ["0", "1"],
    json: ["{}", "{\"enabled\":true}"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    MULTI_VALUE: MULTI_VALUE,
    DEFAULT_VARIATIONS: DEFAULT_VARIATIONS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (variations, identifiers, values, labels, roles, scopes) are
     * edited as text: variations one per line, the others "a, b".
     */
    emptyForms: function () {
      return {
        // configuration (Configure)
        instance: { id: "", name: "", description: "", environment: "development", labels: "", edit: false },
        flag: { id: "", instanceId: "", name: "", description: "", type: "boolean", state: "disabled",
          variations: DEFAULT_VARIATIONS.boolean.join("\n"), defaultVariation: "false", offVariation: "false",
          variationList: [{ key: "true" }, { key: "false" }], expiresAt: null, owner: "", labels: "", edit: false },
        rule: { id: "", flagId: "", flagType: "boolean", variationList: [], name: "", description: "",
          ruleType: "identifiers", priority: 100, enabled: true, variation: "", identifiers: "", percentage: 10,
          attribute: "", operator: "equals", values: "", edit: false },
        copy: { id: "", number: "", instanceId: "" },
        // identity and access management (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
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
        instanceEnvironment: "",
        flagInstance: "",
        flagState: "",
        flagType: "",
        flagSpecial: "",
        logSeverity: "",
        logCategory: "",
        // evaluation console
        evaluation: { instanceId: "", flagName: "", identifier: "", attributes: "", results: [], history: [], curl: "" },
        // flag page: the flag, its quick test
        detail: {},
        test: { identifier: "", attributes: "", text: "", type: "None" },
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

    /** Variations: one per line (JSON values may contain commas). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /**
     * Attributes of the evaluation console: "plan=gold, country=DE" or lines
     * → ["plan=gold", "country=DE"] (entries without "=" are dropped).
     */
    attributes: function (text) {
      return this.list(text).filter(function (a) { return a.indexOf("=") > 0; }).map(function (a) {
        var i = a.indexOf("=");
        return a.substring(0, i).trim() + "=" + a.substring(i + 1).trim();
      });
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

    /** A date of a DatePicker (or an ISO text) → end of that day in UTC, "" for none (Edm.DateTimeOffset). */
    endOfDay: function (value) {
      if (!value) {
        return "";
      }
      var d = value instanceof Date ? value : new Date(value);
      if (isNaN(d.getTime())) {
        return "";
      }
      return new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate(), 23, 59, 59)).toISOString()
        .replace(".000Z", "Z");
    },

    /** Path of an entity with a string key: "/Flags('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
