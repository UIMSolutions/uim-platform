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
    // environments
    production: "Error", staging: "Warning", test: "Information", development: "None",
    // findings
    open: "Error", inProgress: "Warning", resolved: "Success", accepted: "Information", falsePositive: "None",
    // exceptions
    requested: "Warning", approved: "Success", rejected: "Error", expired: "None", revoked: "None",
    // scans
    completed: "Success", failed: "Error",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "None", warning: "Warning", error: "Error"
  };

  /** Severity (of advisories, findings, the risk of an application) → indication colour. */
  var SEVERITY_STATES = {
    critical: "Indication01", high: "Indication02", medium: "Indication03", low: "Indication05", none: "None"
  };

  var SEVERITY_RANK = { critical: 4, high: 3, medium: 2, low: 1, none: 0 };

  var ICONS = {
    production: "sap-icon://factory", staging: "sap-icon://shipping-status", test: "sap-icon://lab",
    development: "sap-icon://developer-settings",
    critical: "sap-icon://alert", high: "sap-icon://warning", medium: "sap-icon://message-warning",
    low: "sap-icon://hint", none: "sap-icon://sys-enter-2",
    open: "sap-icon://status-error", inProgress: "sap-icon://status-in-process", resolved: "sap-icon://status-positive",
    accepted: "sap-icon://permission", falsePositive: "sap-icon://status-inactive",
    requested: "sap-icon://pending", approved: "sap-icon://accept", rejected: "sap-icon://decline",
    expired: "sap-icon://past", revoked: "sap-icon://undo",
    completed: "sap-icon://sys-enter-2", failed: "sap-icon://error",
    manual: "sap-icon://person-placeholder", scheduled: "sap-icon://date-time", pipeline: "sap-icon://process",
    demo: "sap-icon://lab",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // search hits and notification targets
    application: "sap-icon://product", component: "sap-icon://technical-object", advisory: "sap-icon://document-text",
    finding: "sap-icon://quality-issue", exception: "sap-icon://permission", scan: "sap-icon://inspection",
    user: "sap-icon://person-placeholder", role: "sap-icon://role",
    // notification kinds
    criticalFinding: "sap-icon://alert", overdueFinding: "sap-icon://past", exceptionRequested: "sap-icon://permission",
    exceptionExpiring: "sap-icon://fob-watch", unscannedApp: "sap-icon://pending",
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
  var GOOD_KPIS = ["resolvedLast30Days"];
  var ERROR_KPIS = ["criticalFindings", "overdueFindings", "exploitedAdvisories", "lockedUsers"];
  var CRITICAL_KPIS = ["highFindings", "unscannedApplications", "vulnerableComponents", "pendingExceptions",
    "warningsLast24h", "riskScore"];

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

    /** Indication colour of a severity or risk level ("critical" → Indication01). */
    severityState: function (value) {
      return SEVERITY_STATES[value] || "None";
    },

    /** Rank of a severity for sorting and comparisons (critical 4 … none 0). */
    severityRank: function (value) {
      return SEVERITY_RANK[value] || 0;
    },

    /** "9.8" (a CVSS base score); "" for none. */
    cvss: function (value) {
      var n = num(value);
      return n === null || n === 0 ? "" : n.toFixed(1);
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

    /** NumericContent colour of a KPI: critical and overdue findings and locks stand out. */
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

    /** "12 / 3 / 1 / 0": active findings per severity (critical, high, medium, low). */
    severityCounts: function (critical, high, medium, low) {
      return [critical, high, medium, low].map(function (v) { return integer.format(num(v) || 0); }).join(" / ");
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

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
