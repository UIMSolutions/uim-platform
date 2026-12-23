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
    ["providers", "sap-icon://it-system", "providers"],
    ["activeProviders", "sap-icon://connected", "providers?providerStatus=active"],
    ["dataProducts", "sap-icon://database", "products"],
    ["enabledDataProducts", "sap-icon://accept", "products?productEnabled=true"],
    ["rules", "sap-icon://chain-link", "rules"],
    ["activeRules", "sap-icon://overlay", "rules?ruleActive=true"],
    ["sourceRecords", "sap-icon://document", "products"],
    ["profiles", "sap-icon://customer-view", "profiles"],
    ["mergedProfiles", "sap-icon://combine", "profiles?profileMerged=true"],
    ["mergeRatePercent", "sap-icon://pie-chart", "profiles"],
    ["runsLast24h", "sap-icon://process", "runs"],
    ["failedRunsLast24h", "sap-icon://error", "runs?runStatus=failed"],
    ["successRatePercent", "sap-icon://line-chart", "runs"],
    ["findings", "sap-icon://message-warning", "check"],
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

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/composer.d). */
  var LISTS = {
    providerStates: ["active", "inactive", "pending"],
    systemTypes: ["s4hanaCloud", "s4hanaCloudPrivate", "s4hanaOnPremise", "successFactors", "salesCloud", "serviceCloud",
      "commerceCloud", "marketingCloud", "ariba", "datasphere", "thirdParty"],
    productStates: ["active", "inactive", "pending", "error"],
    unificationModels: ["deterministic", "probabilistic"],
    qualityRanks: ["critical", "high", "medium", "low", "minimal"],
    timestampFormats: ["iso", "unixSeconds", "unixMillis", "microsoftJson", "custom"],
    transformations: ["none", "trim", "upper", "lower", "toString", "toNumber", "toDate", "digits", "prefix", "suffix"],
    dataTypes: ["string", "number", "integer", "boolean", "date", "dateTime", "object", "array"],
    profileAttributes: ["externalId", "firstName", "lastName", "fullName", "email", "phone", "street", "city", "postalCode",
      "country", "countryCode", "birthDate", "company"],
    runStates: ["completed", "failed"],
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

    /**
     * The attributes of a data product schema (JSON list of {name, dataType,
     * required, description}) as rows of the schema editor.
     */
    schemaRows: function (schema) {
      return this.jsonList(schema).map(function (a) {
        return { name: a.name || "", dataType: a.dataType || "string", required: !!a.required, description: a.description || "" };
      });
    },

    /** The rows of the schema editor → the JSON text of a data product; rows without a name are dropped. */
    schemaText: function (rows) {
      var attributes = (rows || []).filter(function (r) { return String(r.name || "").trim(); }).map(function (r) {
        var a = { name: r.name.trim(), dataType: r.dataType || "string" };
        if (r.required) {
          a.required = true;
        }
        if (r.description) {
          a.description = r.description;
        }
        return a;
      });
      return attributes.length ? JSON.stringify(attributes) : "";
    },

    /** The attributes of a source record (JSON object) as rows {name, value}. */
    attributeRows: function (text) {
      var value;
      try {
        value = typeof text === "string" ? JSON.parse(text || "{}") : text || {};
      } catch (e) {
        return [];
      }
      if (!value || typeof value !== "object" || Array.isArray(value)) {
        return [];
      }
      return Object.keys(value).sort().map(function (k) {
        var v = value[k];
        return { name: k, value: v !== null && typeof v === "object" ? JSON.stringify(v) : String(v) };
      });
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
        // the catalog (Configure): providers, data products, rules, source configurations, attribute mappings
        provider: { id: "", name: "", description: "", status: "active", systemType: "s4hanaCloud", connectionUrl: "",
          region: "", edit: false },
        product: { id: "", providerId: "", name: "", description: "", status: "active", namespace: "",
          schemaVersion: "1.0.0", schema: "", schemaRows: [{ name: "id", dataType: "string", required: true, description: "" }],
          enabled: true, edit: false },
        rule: { id: "", name: "", description: "", priority: "100", model: "deterministic", identifierAttributes: "email",
          unique: false, triggerMerge: true, preventMerge: false, active: true, matchThreshold: "90", edit: false },
        config: { id: "", name: "", dataProductId: "", qualityRank: "medium", timestampFormat: "iso", timestampField: "",
          timestampPattern: "", identifierMappings: "", enabled: true, disabledRuleIds: "", edit: false },
        mapping: { id: "", configId: "", sourceAttributeName: "", sourceDataType: "string", targetAttributeName: "email",
          targetDataType: "string", transformation: "none", transformationParameter: "", delimiter: " ", sortOrder: "",
          active: true, edit: false },
        // composition (Compose)
        ingest: { dataProductId: "", records: "", externalIdAttribute: "id" },
        run: { name: "", description: "", dataProductIds: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxDataProducts: "", maxRunsPerDay: "", maxUsers: "", edit: false }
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
        providerStatus: "",
        providerType: "",
        productProvider: "",
        productStatus: "",
        productEnabled: "",
        ruleModel: "",
        ruleActive: "",
        runStatus: "",
        profileMerged: "",
        logSeverity: "",
        logCategory: "",
        // the data product page: its source configuration, the records shown, the rules (config dialog)
        product: { id: "", configId: "", hasConfig: false },
        ruleChoices: [],
        productChoices: [],
        // the composition check (overview, runs) and the run / profile pages
        check: { done: false, valid: false, errors: 0, warnings: 0, findings: [] },
        run: null,
        profile: null,
        record: { id: "", rows: [] },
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
