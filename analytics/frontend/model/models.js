sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** Value lists of the selects: the domain enumerations of the backend (domain/enumerations/analytics.d). */
  var LISTS = {
    connectionTypes: ["datasphere", "hana", "s4hana", "bw", "odata", "sql", "file"],
    connectionModes: ["live", "import"],
    connectionStates: ["active", "inactive", "error"],
    authentications: ["sso", "basic", "oauth2", "none"],
    assetKinds: ["story", "dashboard", "model", "planning", "dataset"],
    assetStates: ["draft", "published", "archived"],
    visibilities: ["team", "private", "public"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /**
   * The entity sets of the analytics: search hit type, list page, title of
   * one object, edit dialog and the member shown as a text block.
   */
  var ENTITIES = {
    Connections: { type: "connection", route: "connections", title: "connection", dialog: "connection" },
    Assets: { type: "asset", route: "assets", title: "asset", dialog: "asset" }
  };

  /** Attributes whose values are enumerations (translated in the details). */
  var ENUM_ATTRIBUTES = ["status", "connectionType", "mode", "authentication", "kind", "visibility"];

  /** References and the member with the name of what they refer to. */
  var REFERENCES = { connectionId: "connectionName" };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    LISTS: LISTS,
    ENTITIES: ENTITIES,
    ENUM_ATTRIBUTES: ENUM_ATTRIBUTES,

    /** The entity of a search hit or notification type ("asset"), or undefined. */
    entityOf: function (type) {
      return Object.keys(ENTITIES).map(function (set) { return ENTITIES[set]; })
        .filter(function (e) { return e.type === type; })[0];
    },

    /** Members of a row for the details: no text blocks, no empty values, names instead of their ids. */
    detailMembers: function (row) {
      return Object.keys(row).filter(function (name) {
        var value = row[name];
        if (name.charAt(0) === "@" || name === "tenantId" || name === "lastError") { // lastError: the text block of the details
          return false;
        }
        if (value === null || value === undefined || value === "" || (Array.isArray(value) && value.length === 0)) {
          return false;
        }
        return !(REFERENCES[name] && row[REFERENCES[name]]);
      });
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /** The filters of the list pages (property → value). */
    emptyFilters: function () {
      return {
        connections: { connectionType: "", status: "" },
        assets: { kind: "", status: "", connectionId: "" }
      };
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs) with the
     * defaults of the backend. Dimensions, measures and tags are edited as
     * text "a, b", the roles of a user and the scopes of a role as text "a, b". Passwords
     * are write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // content (Manage)
        connection: { id: "", name: "", description: "", connectionType: "datasphere", mode: "live", status: "active",
          authentication: "sso", sourceSystem: "", url: "", technicalUser: "", defaultSchema: "", edit: false },
        asset: { id: "", name: "", description: "", kind: "story", visibility: "team", connectionId: "", sourceSystem: "",
          folder: "", dimensions: "", measures: "", tags: "", edit: false },
        copy: { id: "", name: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxConnections: "", maxAssets: "", maxUsers: "",
          edit: false }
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
        filters: this.emptyFilters(),
        logSeverity: "",
        logCategory: "",
        // the details dialog
        details: { set: "", id: "", dialog: "", status: "", title: "", rows: [], content: "", contentLabel: "" },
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

    /** Path of an entity with a string key: "/Assets('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
