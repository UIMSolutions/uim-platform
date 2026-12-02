sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat",
  "sap/ui/core/format/FileSizeFormat"
], function (DateFormat, NumberFormat, FileSizeFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var size = FileSizeFormat.getInstance({ maxFractionDigits: 1 });

  /** Status value → sap.ui.core.ValueState / IndicationColor */
  var STATES = {
    // workspaces
    provisioning: "Information", running: "Success", stopped: "None", failed: "Error",
    // clusters
    pending: "Information", restarting: "Warning", resizing: "Warning", terminating: "Warning", terminated: "None",
    error: "Error",
    // SQL warehouses
    starting: "Information", stopping: "Warning",
    // jobs and runs
    active: "Success", paused: "Warning", queued: "Information", succeeded: "Success", timedOut: "Error",
    cancelled: "None", skipped: "None",
    // data products
    available: "Success", unavailable: "Error",
    // models
    none: "None", staging: "Warning", production: "Success", archived: "None",
    // log severities
    info: "Information", warning: "Warning"
  };

  var ICONS = {
    provisioning: "sap-icon://pending", running: "sap-icon://media-play", stopped: "sap-icon://stop",
    failed: "sap-icon://error", pending: "sap-icon://pending", restarting: "sap-icon://synchronize",
    resizing: "sap-icon://resize", terminating: "sap-icon://stop", terminated: "sap-icon://stop", error: "sap-icon://error",
    starting: "sap-icon://pending", stopping: "sap-icon://stop", paused: "sap-icon://media-pause",
    queued: "sap-icon://lateness", succeeded: "sap-icon://accept", timedOut: "sap-icon://fob-watch",
    cancelled: "sap-icon://decline", skipped: "sap-icon://media-forward", available: "sap-icon://connected",
    unavailable: "sap-icon://disconnected", staging: "sap-icon://lab", production: "sap-icon://shipping-status",
    archived: "sap-icon://attachment-zip-file"
  };

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_running", "enum_spark-jar"), the value itself if unknown. */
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

    /** 2048 → "2 KB" */
    bytes: function (value) {
      return value === undefined || value === null || value === "" ? "" : size.format(Number(value));
    },

    /** 3725 → "1:02:05", 59 → "0:59" */
    duration: function (seconds) {
      if (seconds === undefined || seconds === null || seconds === "") {
        return "";
      }
      var s = Math.max(0, Math.floor(Number(seconds)));
      var h = Math.floor(s / 3600);
      var m = Math.floor((s % 3600) / 60);
      var r = s % 60;
      var pad = function (n) { return (n < 10 ? "0" : "") + n; };
      return h > 0 ? h + ":" + pad(m) + ":" + pad(r) : m + ":" + pad(r);
    },

    /** NumericContent colour of a KPI: failures, warnings and locks stand out. */
    kpiColor: function (kpi, value) {
      if (!Number(value)) {
        return "Neutral";
      }
      if (["failedRunsLast24h", "warningsLast24h", "lockedUsers"].indexOf(kpi) >= 0) {
        return "Error";
      }
      if (kpi === "activeRuns") {
        return "Critical";
      }
      return ["succeededRunsLast24h", "productionModels", "runningClusters"].indexOf(kpi) >= 0 ? "Good" : "Neutral";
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
