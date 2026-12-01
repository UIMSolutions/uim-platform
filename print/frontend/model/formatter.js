sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat",
  "sap/ui/core/format/FileSizeFormat"
], function (DateFormat, NumberFormat, FileSizeFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var date = DateFormat.getDateInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var size = FileSizeFormat.getInstance({ maxFractionDigits: 1 });

  /** Status value → sap.ui.core.ValueState / IndicationColor */
  var STATES = {
    // print tasks
    pending: "Information", fetched: "Indication05", processing: "Warning", printed: "Success", failed: "Error",
    cancelled: "None",
    // queues
    active: "Success", paused: "Warning", inactive: "None",
    // printers
    online: "Success", offline: "Error", error: "Error", maintenance: "Warning", unknown: "None",
    // print clients
    registered: "Information",
    // log severities
    info: "Information", warning: "Warning"
  };

  var ICONS = {
    pending: "sap-icon://pending", fetched: "sap-icon://download", processing: "sap-icon://process",
    printed: "sap-icon://accept", failed: "sap-icon://error", cancelled: "sap-icon://decline",
    active: "sap-icon://media-play", paused: "sap-icon://media-pause", inactive: "sap-icon://stop",
    online: "sap-icon://connected", offline: "sap-icon://disconnected", maintenance: "sap-icon://wrench",
    unknown: "sap-icon://question-mark", registered: "sap-icon://add-employee"
  };

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_pending", "enum_raw-socket"), the value itself if unknown. */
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

    date: function (value) {
      if (!value) {
        return "";
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? "" : date.format(d);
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

    /** 2048 → "2 KB" */
    bytes: function (value) {
      return value === undefined || value === null || value === "" ? "" : size.format(Number(value));
    },

    /** NumericContent colour of a KPI: failures, warnings and locks stand out. */
    kpiColor: function (kpi, value) {
      if (!Number(value)) {
        return "Neutral";
      }
      if (["failedTasks", "warningsLast24h", "lockedUsers", "unavailablePrinters"].indexOf(kpi) >= 0) {
        return "Error";
      }
      if (kpi === "pausedQueues" || kpi === "pendingTasks") {
        return "Critical";
      }
      return kpi === "printedLast24h" ? "Good" : "Neutral";
    },

    /** "Color · Duplex" of a printer or task. */
    capabilities: function (color, duplex) {
      var bundle = this && this.getOwnerComponent ? this.getOwnerComponent().getModel("i18n").getResourceBundle() : null;
      var parts = [];
      if (color) {
        parts.push(bundle ? bundle.getText("color") : "Color");
      }
      if (duplex) {
        parts.push(bundle ? bundle.getText("duplex") : "Duplex");
      }
      return parts.join(" · ");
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

    /** Pretty print a JSON text (log details); the text itself if it is no JSON. */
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
