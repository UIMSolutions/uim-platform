sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview. */
  var KPIS = ["applications", "activeApplications", "changes", "customerChanges", "draftChanges", "userChanges",
    "variants", "versions", "drafts", "personalizations", "personalizedUsers", "users", "lockedUsers",
    "warningsLast24h"];

  var LAYERS = ["VENDOR", "PARTNER", "CUSTOMER_BASE", "CUSTOMER", "USER"];

  return {
    KPIS: KPIS,
    LAYERS: LAYERS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). JSON contents
     * are edited as text; list valued members one entry per line
     * (dependentSelectors) or comma separated (roles, scopes).
     */
    emptyForms: function () {
      return {
        application: { id: "", name: "", description: "", namespace: "", appVersion: "1.0.0", owner: "", status: "active",
          adaptationEnabled: true, personalizationEnabled: true, validFrom: "", validTo: "", edit: false },
        change: { id: "", applicationId: "", layer: "CUSTOMER", changeType: "rename", selector: "", controlType: "",
          content: "{\n  \n}", dependentSelectors: "", userId: "", edit: false },
        variant: { id: "", applicationId: "", persistencyKey: "", variantType: "filterBar", name: "", content: "{\n  \n}",
          layer: "USER", visibility: "private", isDefault: false, executeOnSelect: false, edit: false },
        personalization: { id: "", applicationId: "", controlId: "", scope: "control", aspect: "columns", content: "{\n  \n}",
          edit: false },
        version: { id: "", applicationId: "", title: "", description: "", edit: false },
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "EndUser", locked: false, edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, flex data preview, profile. */
    createViewModel: function () {
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        applicationId: "",
        layerFilter: "",
        logSeverity: "",
        logCategory: "",
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        flexData: { draft: false, text: "", etag: "", changes: 0, variants: 0, personalization: 0, busy: false },
        form: this.emptyForms()
      });
    },

    /** "a\n b\n\n" → ["a", "b"] (one entry per line). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\r?\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** "a, b; c" → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** Pretty JSON text for an editor; the text itself if it is no JSON. */
    prettyJson: function (text) {
      if (!text) {
        return "{\n}";
      }
      try {
        return JSON.stringify(JSON.parse(text), null, 2);
      } catch (e) {
        return String(text);
      }
    },

    /** Compact JSON text, or null if the text is no JSON object. */
    compactJson: function (text) {
      try {
        var value = JSON.parse(String(text || "{}").trim() || "{}");
        return value && typeof value === "object" && !Array.isArray(value) ? JSON.stringify(value) : null;
      } catch (e) {
        return null;
      }
    },

    /** Path of an entity with a string key: "/Changes('c')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
