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
    ["keystores", "sap-icon://key", "keystores"],
    ["activeKeystores", "sap-icon://status-positive", "keystores?ksStatus=active"],
    ["disabledKeystores", "sap-icon://status-inactive", "keystores?ksStatus=disabled"],
    ["applicationKeystores", "sap-icon://product", "keystores?ksLevel=application"],
    ["subscriptionKeystores", "sap-icon://customer", "keystores?ksLevel=subscription"],
    ["entries", "sap-icon://attachment-zip-file", "entries"],
    ["certificateEntries", "sap-icon://badge", "entries?entryType=trustedCertificate"],
    ["privateKeyEntries", "sap-icon://locked", "entries?entryType=privateKey"],
    ["expiringEntries", "sap-icon://fob-watch", "entries?entryValidity=expiring"],
    ["expiredEntries", "sap-icon://past", "entries?entryValidity=expired"],
    ["passwords", "sap-icon://shield", "passwords"],
    ["passwordReads", "sap-icon://show", "passwords"],
    ["lookups", "sap-icon://search", "keystores"],
    ["lookupsLast24h", "sap-icon://history", "keystores"],
    ["changesLast24h", "sap-icon://edit", "notifications"]
  ];

  /** KPIs only administrators see (the backend counts users, tenants and the audit log). */
  var ADMIN_KPIS = [
    ["users", "sap-icon://employee", "admin:users"],
    ["lockedUsers", "sap-icon://locked", "admin:users"],
    ["roles", "sap-icon://role", "admin:roles"],
    ["tenants", "sap-icon://building", "admin:tenants"],
    ["warningsLast24h", "sap-icon://message-warning", "admin:logs"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/keystore.d). */
  var LISTS = {
    keystoreFormats: ["p12", "jks", "jceks", "pem"],
    levels: ["account", "application", "subscription"],
    keystoreStates: ["active", "disabled"],
    entryTypes: ["trustedCertificate", "certificate", "privateKey", "secretKey"],
    entryFormats: ["pem", "der"],
    validityStates: ["valid", "expiring", "expired", "notYetValid", "unknown"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** File extensions → keystore format (upload dialog). */
  var EXTENSIONS = { p12: "p12", pfx: "p12", jks: "jks", jceks: "jceks", pem: "pem", crt: "pem", cer: "pem",
    key: "pem" };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    EXTENSIONS: EXTENSIONS,

    /** Is a keystore format binary (base64 on the wire)? */
    isBinary: function (format) {
      return format === "p12" || format === "jks" || format === "jceks";
    },

    /** Format of a file name ("erp.pfx" → "p12"), or "" if unknown. */
    formatOf: function (fileName) {
      var m = /\.([a-z0-9]+)$/.exec(String(fileName || "").toLowerCase());
      return (m && EXTENSIONS[m[1]]) || "";
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). The roles of a
     * user and the scopes of a role are edited as text "a, b". Secrets
     * (keystore files and passwords, entry contents, password values) are
     * write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // keystores (Manage): file and password are write-only (empty keeps them)
        keystore: { id: "", name: "", description: "", format: "p12", level: "account", accountId: "",
          applicationId: "", subscriptionId: "", content: "", password: "", status: "active", fileName: "",
          hasPassword: false, edit: false },
        entry: { id: "", keystoreId: "", alias: "", description: "", entryType: "trustedCertificate", format: "pem",
          content: "", keyAlgorithm: "", validFrom: "", validTo: "", edit: false },
        keyPassword: { id: "", alias: "", description: "", accountId: "", applicationId: "", keystoreId: "",
          value: "", edit: false },
        // lookup (Lookup): what an application receives for a keystore name
        lookup: { name: "", accountId: "", applicationId: "", subscriptionId: "" },
        readPassword: { alias: "", accountId: "", applicationId: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxKeystores: "", maxEntries: "", maxPasswords: "", edit: false }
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
        ksFormat: "",
        ksLevel: "",
        ksStatus: "",
        ksValidity: "",
        entryKeystore: "",
        entryType: "",
        entryValidity: "",
        focusEntry: "",
        pwKeystore: "",
        focusPassword: "",
        logSeverity: "",
        logCategory: "",
        // lookup result (keystore page and lookup dialog), a revealed password
        lookup: null,
        revealed: null,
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

    /** Path of an entity with a string key: "/Keystores('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
