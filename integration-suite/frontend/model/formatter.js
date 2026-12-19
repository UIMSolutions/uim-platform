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
    // packages, mappings, APIs
    draft: "Information", released: "Success", deprecated: "Warning", published: "Success", retired: "None",
    // runtime of flows
    notDeployed: "None", started: "Success",
    // messages
    completed: "Success", failed: "Error", retried: "Information", cancelled: "None",
    // severities, notification priorities
    critical: "Error", high: "Error", medium: "Warning", low: "Information", none: "None",
    // queues, subscriptions, partners, service accounts, tenants, webhooks
    active: "Success", inactive: "None", revoked: "Error", suspended: "Error", failing: "Error",
    // plans
    free: "None", standard: "Information", enterprise: "Success",
    // severities of the audit log (and the runtime status "error")
    info: "None", warning: "Warning", error: "Error"
  };

  var ICONS = {
    // states
    draft: "sap-icon://write-new", released: "sap-icon://sys-enter-2", deprecated: "sap-icon://warning2",
    published: "sap-icon://internet-browser", retired: "sap-icon://decline",
    notDeployed: "sap-icon://status-inactive", started: "sap-icon://status-positive",
    completed: "sap-icon://sys-enter-2", failed: "sap-icon://message-error", retried: "sap-icon://redo",
    cancelled: "sap-icon://cancel",
    active: "sap-icon://status-positive", inactive: "sap-icon://status-inactive", revoked: "sap-icon://locked",
    suspended: "sap-icon://locked",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // directions
    inbound: "sap-icon://arrow-left", outbound: "sap-icon://arrow-right", bidirectional: "sap-icon://switch-views",
    // channels
    api: "sap-icon://connected", ui: "sap-icon://laptop", cli: "sap-icon://screen-split-one", demo: "sap-icon://add-product",
    retry: "sap-icon://redo",
    // search hits and notification targets
    "package": "sap-icon://product", flow: "sap-icon://process", mapping: "sap-icon://combine",
    apiProxy: "sap-icon://internet-browser", apiProduct: "sap-icon://cart", queue: "sap-icon://inbox",
    subscription: "sap-icon://feeder-arrow", partner: "sap-icon://customer-and-supplier", message: "sap-icon://email",
    webhook: "sap-icon://chain-link", account: "sap-icon://key",
    tenant: "sap-icon://building", user: "sap-icon://person-placeholder", role: "sap-icon://role",
    log: "sap-icon://activity-items",
    // notification kinds
    failedMessages: "sap-icon://message-error", failedDeployment: "sap-icon://status-error",
    undeployedChanges: "sap-icon://edit", fullQueue: "sap-icon://warning2",
    failingWebhook: "sap-icon://chain-link", expiringAccount: "sap-icon://fob-watch", quota: "sap-icon://gauge",
    suspendedTenant: "sap-icon://locked", change: "sap-icon://edit", lockedUser: "sap-icon://locked",
    failedLogins: "sap-icon://alert"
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

  /** "850 ms", "12.5 s", "3 min 20 s", "2 h 5 min" (processing time of a message). */
  function duration(value) {
    var ms = num(value);
    if (ms === null || ms < 0) {
      return "";
    }
    if (ms < 1000) {
      return integer.format(ms) + " ms";
    }
    var s = ms / 1000;
    if (s < 60) {
      return decimal.format(s) + " s";
    }
    var m = Math.floor(s / 60);
    if (m < 60) {
      return m + " min " + Math.round(s - 60 * m) + " s";
    }
    return Math.floor(m / 60) + " h " + (m % 60) + " min";
  }

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["deployedFlows", "publishedApis", "activePartners"];
  var ERROR_KPIS = ["failedDeployments", "failedLast24h", "openFailures", "failingWebhooks", "lockedUsers",
    "suspendedTenants"];
  var CRITICAL_KPIS = ["flowsWithChanges", "fullQueues", "warningsLast24h"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_percentage", "enum_greaterThan"), the value itself if unknown. */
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

    /** NumericContent colour of a KPI: failures, approvals and locks stand out. */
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

    duration: duration,

    /** Duration between two times (ms since the epoch or ISO texts); "" if not finished. */
    span: function (from, to) {
      var a = from ? new Date(from).getTime() : NaN;
      var b = to ? new Date(to).getTime() : NaN;
      return isNaN(a) || isNaN(b) ? "" : duration(b - a);
    },

    /** "512 B", "12.5 KB", "3.4 MB" (size of a payload). */
    bytes: function (value) {
      var n = num(value);
      if (n === null || n < 0) {
        return "";
      }
      if (n < 1024) {
        return integer.format(n) + " B";
      }
      if (n < 1024 * 1024) {
        return decimal.format(n / 1024) + " KB";
      }
      return decimal.format(n / 1024 / 1024) + " MB";
    },

    /** "1,024 KB" or "∞" (a limit in KB; 0: unlimited / the plan's). */
    kb: function (value) {
      var n = num(value);
      return n && n > 0 ? integer.format(n) + " KB" : "∞";
    },

    /** Fill level of a queue: 80 % warns, full is an error. */
    fillState: function (percent) {
      var n = num(percent) || 0;
      return n >= 100 ? "Error" : n >= 80 ? "Warning" : "Success";
    },

    /** "http → sftp" (adapters of a flow). */
    route: function (sender, receiver) {
      return (sender || "?") + " → " + (receiver || "?");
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

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
