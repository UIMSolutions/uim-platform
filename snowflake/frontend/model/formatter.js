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
    // accounts, connectors, warehouses, databases, shares, requests, tenants
    pending: "Warning", processing: "Information", active: "Success", inactive: "None", failed: "Error",
    suspended: "Warning", enrolling: "Information", error: "Error", revoked: "None", started: "Success",
    resizing: "Information", starting: "Information", stopping: "Information", dropped: "Error", sharing: "Information",
    syncing: "Information", completed: "Success", cancelled: "None",
    // severities of notifications and the audit log, plans of tenants
    high: "Error", medium: "Warning", low: "Information", info: "Information", warning: "Warning",
    free: "None", standard: "Information", enterprise: "Success"
  };

  var ICONS = {
    pending: "sap-icon://pending", processing: "sap-icon://process", active: "sap-icon://status-positive",
    inactive: "sap-icon://status-inactive", failed: "sap-icon://decline", suspended: "sap-icon://media-pause",
    enrolling: "sap-icon://process", error: "sap-icon://message-error", revoked: "sap-icon://disconnected",
    started: "sap-icon://media-play", resizing: "sap-icon://resize", starting: "sap-icon://process",
    stopping: "sap-icon://process", dropped: "sap-icon://delete", sharing: "sap-icon://process",
    syncing: "sap-icon://synchronize", completed: "sap-icon://sys-enter-2", cancelled: "sap-icon://cancel",
    high: "sap-icon://warning2", medium: "sap-icon://message-warning", low: "sap-icon://hint",
    info: "sap-icon://hint", warning: "sap-icon://message-warning",
    // search hits and notification targets
    account: "sap-icon://cloud", connector: "sap-icon://connected", warehouse: "sap-icon://factory",
    database: "sap-icon://database", share: "sap-icon://share-2", snowflakeRole: "sap-icon://permission",
    request: "sap-icon://request", tenant: "sap-icon://building", user: "sap-icon://person-placeholder",
    role: "sap-icon://role", log: "sap-icon://activity-items",
    // notification kinds
    connectorError: "sap-icon://disconnected", shareError: "sap-icon://error", sharesStale: "sap-icon://history",
    warehousesAlwaysOn: "sap-icon://lead-outdated", requestFailed: "sap-icon://decline",
    requestsPending: "sap-icon://request", quota: "sap-icon://gauge", suspendedTenant: "sap-icon://locked",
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
  var GOOD_KPIS = ["activeAccounts", "activeConnectors", "activeShares"];
  var ERROR_KPIS = ["connectorErrors", "shareErrors", "failedRequests", "lockedUsers"];
  var CRITICAL_KPIS = ["pendingAccounts", "suspendedAccounts", "alwaysOnWarehouses", "staleShares", "openRequests",
    "logWarningsLast24h"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_active"), the value itself if unknown. */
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

    /** Seconds until a warehouse suspends itself: "45 s", "5 min", "2 h"; "" for 0 (it never does). */
    seconds: function (value) {
      var n = num(value);
      if (!n) {
        return "";
      }
      if (n % 3600 === 0) {
        return integer.format(n / 3600) + " h";
      }
      return n % 60 === 0 ? integer.format(n / 60) + " min" : integer.format(n) + " s";
    },

    /** "2.4 KB", "512 B" */
    bytes: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      if (n < 1024) {
        return integer.format(n) + " B";
      }
      return decimal.format(n / 1024) + " KB";
    },

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
