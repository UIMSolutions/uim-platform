sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });

  /** Status value → sap.ui.core.ValueState / IndicationColor */
  var STATES = {
    // teams, functions, contexts, rules, definitions
    active: "Success", inactive: "Warning", archived: "None", draft: "Information",
    // determinations
    success: "Success", noAgentFound: "Warning", error: "Error",
    // RACI roles
    responsible: "Success", accountable: "Information", consulted: "None", informed: "None",
    // log severities
    info: "Information", warning: "Warning"
  };

  var ICONS = {
    active: "sap-icon://status-positive", inactive: "sap-icon://status-inactive", archived: "sap-icon://attachment-zip-file",
    draft: "sap-icon://request", success: "sap-icon://accept", noAgentFound: "sap-icon://warning", error: "sap-icon://error",
    directAssignment: "sap-icon://employee", teamBased: "sap-icon://group", businessRule: "sap-icon://decision",
    hierarchical: "sap-icon://org-chart", global: "sap-icon://world", regional: "sap-icon://map-2",
    site: "sap-icon://building"
  };

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_teamBased", "enum_noAgentFound"), the value itself if unknown. */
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


    /** NumericContent colour of a KPI: failures, warnings and locks stand out. */
    kpiColor: function (kpi, value) {
      if (!Number(value)) {
        return "Neutral";
      }
      if (["failedDeterminationsLast24h", "lockedUsers"].indexOf(kpi) >= 0) {
        return "Error";
      }
      if (kpi === "warningsLast24h") {
        return "Critical";
      }
      return ["determinationsLast24h", "activeRules", "activeDefinitions"].indexOf(kpi) >= 0 ? "Good" : "Neutral";
    },

    /** 1534 µs → "1.5 ms" */
    micros: function (value) {
      if (value === undefined || value === null || value === "") {
        return "";
      }
      var v = Number(value);
      return v < 1000 ? v + " µs" : (v / 1000).toFixed(1) + " ms";
    },

    /** Validity "2026-01-01 – 2026-12-31", open ends as "…" */
    validity: function (from, to) {
      if (!from && !to) {
        return "";
      }
      return (from || "…") + " – " + (to || "…");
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

    /** Pretty print a JSON text (log details, parameters); the text itself if it is no JSON. */
    prettyJson: function (text) {
      if (!text) {
        return "";
      }
      try {
        return JSON.stringify(JSON.parse(text), null, 2);
      } catch (e) {
        return String(text);
      }
    }
  };
});
