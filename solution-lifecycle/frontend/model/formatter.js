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
    // situations
    open: "Warning", inProgress: "Information", escalated: "Error", resolved: "Success", dismissed: "None",
    // templates, actions, rules, tenants
    draft: "Information", active: "Success", inactive: "None", suspended: "Error",
    // resolutions
    automatic: "Success", manual: "Information", none: "None",
    // severities of situations and notifications, plans of tenants
    critical: "Error", high: "Error", medium: "Warning", low: "Information",
    free: "None", standard: "Information", enterprise: "Success",
    // severities of the audit log
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    open: "sap-icon://alert", inProgress: "sap-icon://process", escalated: "sap-icon://high-priority",
    resolved: "sap-icon://sys-enter-2", dismissed: "sap-icon://decline",
    draft: "sap-icon://edit", active: "sap-icon://status-positive", inactive: "sap-icon://status-inactive",
    suspended: "sap-icon://locked", automatic: "sap-icon://robot", manual: "sap-icon://employee",
    critical: "sap-icon://error", high: "sap-icon://warning2", medium: "sap-icon://message-warning", low: "sap-icon://hint",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // action types
    notification: "sap-icon://bell", email: "sap-icon://email", apiCall: "sap-icon://chain-link",
    webhook: "sap-icon://share-2", workflowTrigger: "sap-icon://workflow-tasks", dataUpdate: "sap-icon://edit",
    approval: "sap-icon://approvals", script: "sap-icon://syntax",
    // search hits and notification targets
    template: "sap-icon://document-text", situation: "sap-icon://alert", action: "sap-icon://action",
    rule: "sap-icon://decision", tenant: "sap-icon://building", user: "sap-icon://person-placeholder",
    role: "sap-icon://role", log: "sap-icon://activity-items",
    // notification kinds
    situationEscalated: "sap-icon://high-priority", situationOverdue: "sap-icon://past",
    situationCritical: "sap-icon://error", situationAssigned: "sap-icon://employee",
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
  var GOOD_KPIS = ["resolvedLast24h", "autoResolvedSituations", "automationPercent", "activeRules"];
  var ERROR_KPIS = ["escalatedSituations", "overdueSituations", "criticalSituations", "lockedUsers"];
  var CRITICAL_KPIS = ["openSituations", "unassignedSituations", "draftTemplates", "logWarningsLast24h"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_webAndMobile"), the value itself if unknown. */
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

    /** "48 h", "30 d" (target time of a template) */
    hours: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      return n >= 48 && n % 24 === 0 ? integer.format(n / 24) + " d" : integer.format(n) + " h";
    },

    /** The due date of a situation; empty once it is closed. */
    dueText: function (due, status) {
      return status === "resolved" || status === "dismissed" ? "" : (due ? relative.format(new Date(due)) : "");
    },

    /** State of the due date: overdue open situations are errors. */
    dueState: function (overdue) {
      return bool(overdue) ? "Error" : "None";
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
