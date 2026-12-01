sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });

  var STATES = {
    // applications, versions
    active: "Success", inactive: "None", draft: "Information",
    // log severities
    info: "Information", warning: "Warning", error: "Error",
    // visibility
    "public": "Success", "private": "None"
  };

  var LAYER_STATES = { VENDOR: "Indication05", PARTNER: "Indication06", CUSTOMER_BASE: "Indication07",
    CUSTOMER: "Indication04", USER: "Indication08" };

  return {
    /** Status value → sap.ui.core.ValueState */
    state: function (value) {
      return STATES[value] || "None";
    },

    /** Layer → ObjectStatus indication colour */
    layerState: function (layer) {
      return LAYER_STATES[layer] || "None";
    },

    /** Value → translated text ("enum_draft", "enum_CUSTOMER"), the value itself if unknown. */
    enumText: function (value) {
      if (value === undefined || value === null || value === "") {
        return "";
      }
      var bundle = this && this.getOwnerComponent ? this.getOwnerComponent().getModel("i18n").getResourceBundle() : null;
      var key = "enum_" + value;
      if (bundle && bundle.hasText && bundle.hasText(key)) {
        return bundle.getText(key);
      }
      return String(value);
    },

    dateTime: function (value) {
      if (!value) {
        return "";
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? "" : dateTime.format(d);
    },

    relativeTime: function (value) {
      if (!value) {
        return "";
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? "" : relative.format(d);
    },

    count: function (value) {
      return value === undefined || value === null ? "" : integer.format(value);
    },

    /** Version number for tables: "—" for drafts and unversioned content. */
    versionNumber: function (value) {
      return value ? String(value) : "—";
    },

    /** NumericContent colour of a KPI: warnings and locked users stand out. */
    kpiColor: function (kpi, value) {
      if (!Number(value)) {
        return "Neutral";
      }
      return kpi === "warningsLast24h" || kpi === "lockedUsers" ? "Critical" : kpi === "draftChanges" ? "Good" : "Neutral";
    },

    /** "a, b" → ["a", "b"] (MultiComboBox selectedKeys from a form text) */
    splitList: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** ["a", "b"] → "a, b" */
    join: function (values) {
      return Array.isArray(values) ? values.join(", ") : (values || "");
    },

    /** Pretty print a JSON text (contents, log details); the text itself if it is no JSON. */
    prettyJson: function (text) {
      if (!text) {
        return "";
      }
      try {
        return JSON.stringify(JSON.parse(text), null, 2);
      } catch (e) {
        return String(text);
      }
    },

    /** One line preview of a JSON content (tables). */
    contentPreview: function (text) {
      var t = String(text || "");
      return t.length > 80 ? t.substring(0, 77) + "…" : t;
    }
  };
});
