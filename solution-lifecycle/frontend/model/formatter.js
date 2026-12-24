sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var date = DateFormat.getDateInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var decimal = NumberFormat.getFloatInstance({ groupingEnabled: true, maxFractionDigits: 1 });

  /** Status value → sap.ui.core.ValueState */
  var STATES = {
    // solutions, subscriptions
    deployed: "Success", deploying: "Information", updating: "Information", deleting: "Warning", failed: "Error",
    subscribed: "Success", subscribing: "Information", unsubscribing: "Warning",
    // modules
    started: "Success", starting: "Information", stopping: "Warning", stopped: "None", unknown: "None",
    // operations
    queued: "None", running: "Information", finished: "Success", aborted: "Warning",
    // tenants and their plans
    active: "Success", suspended: "Error", free: "None", standard: "None", provided: "Information", enterprise: "Success",
    // severities of the audit log
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    deployed: "sap-icon://sys-enter-2", deploying: "sap-icon://process", updating: "sap-icon://process",
    deleting: "sap-icon://process", failed: "sap-icon://error",
    subscribed: "sap-icon://sys-enter-2", subscribing: "sap-icon://process", unsubscribing: "sap-icon://process",
    started: "sap-icon://status-positive", stopped: "sap-icon://status-inactive", starting: "sap-icon://process",
    stopping: "sap-icon://process", unknown: "sap-icon://question-mark",
    queued: "sap-icon://pending", running: "sap-icon://media-play", finished: "sap-icon://sys-enter-2",
    aborted: "sap-icon://stop",
    active: "sap-icon://status-positive", suspended: "sap-icon://locked", provided: "sap-icon://share-2",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // operation types
    deploy: "sap-icon://upload-to-cloud", update: "sap-icon://upload", undeploy: "sap-icon://delete",
    subscribe: "sap-icon://chain-link", unsubscribe: "sap-icon://broken-link",
    // search hits and notification targets
    archive: "sap-icon://attachment-zip-file", solution: "sap-icon://product", operation: "sap-icon://activity-items",
    subscription: "sap-icon://chain-link", tenant: "sap-icon://building", user: "sap-icon://person-placeholder",
    role: "sap-icon://role", log: "sap-icon://log",
    // notification kinds
    operationFailed: "sap-icon://error", operationRunning: "sap-icon://media-play",
    operationFinished: "sap-icon://sys-enter-2", updateAvailable: "sap-icon://upload",
    quota: "sap-icon://gauge", suspendedTenant: "sap-icon://locked",
    change: "sap-icon://edit", lockedUser: "sap-icon://locked", failedLogins: "sap-icon://alert"
  };

  /**
   * A number from a binding: OData V4 property bindings take their type from
   * $metadata, so composite bindings hand formatters the formatted text
   * ("6,000" for Edm.Int32, "1.234" in German); null for empty values.
   */
  function num(value) {
    if (value === undefined || value === null || value === "") {
      return null;
    }
    if (typeof value === "number") {
      return value;
    }
    var n = decimal.parse(String(value));
    return isNaN(n) ? Number(value) : n;
  }

  /** Booleans from composite bindings come typed (true) or as text ("true", "Yes"). */
  function bool(value) {
    return value === true || value === "true";
  }

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["deployedSolutions", "finishedLast24h", "activeSubscriptions", "successPercent"];
  var ERROR_KPIS = ["failedSolutions", "failedLast24h", "lockedUsers"];
  var CRITICAL_KPIS = ["updatesAvailable", "logWarningsLast24h"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_deployed"), the value itself if unknown. */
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

    /** Booleans from composite bindings. */
    bool: bool,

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

    /** DatePicker value of an ISO timestamp (null: no date). */
    toDate: function (value) {
      if (!value) {
        return null;
      }
      var d = value instanceof Date ? value : new Date(value);
      return isNaN(d.getTime()) ? null : d;
    },

    count: function (value) {
      var n = num(value);
      return n === null ? "" : integer.format(n);
    },

    /** NumericContent colour of a KPI: failures and locks stand out, warnings warn. */
    kpiColor: function (kpi, value) {
      var n = num(value);
      if (!n) {
        return "Neutral";
      }
      if (ERROR_KPIS.indexOf(kpi) >= 0) {
        return "Error";
      }
      if (CRITICAL_KPIS.indexOf(kpi) >= 0) {
        return "Critical";
      }
      return GOOD_KPIS.indexOf(kpi) >= 0 ? "Good" : "Neutral";
    },

    /** "45 %" */
    percentText: function (value) {
      var n = num(value);
      return n === null ? "" : integer.format(n) + " %";
    },

    /** Share of a part in percent (ProgressIndicator). */
    share: function (part, total) {
      var t = num(total);
      return t ? Math.round(100 * (num(part) || 0) / t) : 0;
    },

    /** "3 / 4" */
    ratio: function (part, total) {
      return integer.format(num(part) || 0) + " / " + integer.format(num(total) || 0);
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
    },

    /** A value in one line, cut after 80 characters. */
    shortValue: function (text) {
      var t = String(text === undefined || text === null ? "" : text).replace(/\s+/g, " ");
      return t.length > 80 ? t.substring(0, 79) + "…" : t;
    },

    /** "250 / 1,000" or "250 / ∞" (usage of a quota; 0 or less: unlimited). */
    quota: function (used, limit) {
      var l = num(limit);
      return integer.format(num(used) || 0) + " / " + (l && l > 0 ? integer.format(l) : "∞");
    },

    /** Usage of a quota in percent (ProgressIndicator); 0 when unlimited. */
    quotaPercent: function (used, limit) {
      var l = num(limit);
      return l && l > 0 ? Math.min(100, Math.round(100 * (num(used) || 0) / l)) : 0;
    },

    /** ProgressIndicator state of a quota: 80 % warns, 100 % is an error. */
    quotaState: function (used, limit) {
      var l = num(limit);
      var share = l && l > 0 ? (num(used) || 0) / l : 0;
      return share >= 1 ? "Error" : share >= 0.8 ? "Warning" : "Success";
    },

    /** "45 s", "2 min 5 s", "1 h 10 min" */
    duration: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      n = Math.round(n);
      if (n < 60) {
        return n + " s";
      }
      if (n < 3600) {
        return Math.floor(n / 60) + " min" + (n % 60 ? " " + n % 60 + " s" : "");
      }
      var minutes = Math.floor(n % 3600 / 60);
      return Math.floor(n / 3600) + " h" + (minutes ? " " + minutes + " min" : "");
    },

    /** "18.4 MB", "2.4 KB", "512 B" */
    bytes: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      if (n < 1024) {
        return integer.format(n) + " B";
      }
      return n < 1048576 ? decimal.format(n / 1024) + " KB" : decimal.format(n / 1048576) + " MB";
    },

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
