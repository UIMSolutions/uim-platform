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
    // flags
    enabled: "Success", disabled: "Warning", archived: "None", expired: "Error",
    // environments
    production: "Error", staging: "Warning", test: "Information", development: "None",
    // evaluation reasons
    rule: "Success", "default": "Information", off: "Warning", notFound: "Error",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "None", warning: "Warning", error: "Error"
  };

  var ICONS = {
    enabled: "sap-icon://status-positive", disabled: "sap-icon://status-inactive", archived: "sap-icon://attachment-zip-file",
    expired: "sap-icon://past",
    production: "sap-icon://factory", staging: "sap-icon://shipping-status", test: "sap-icon://lab",
    development: "sap-icon://developer-settings",
    boolean: "sap-icon://switch-classes", string: "sap-icon://text", number: "sap-icon://number-sign",
    json: "sap-icon://syntax",
    identifiers: "sap-icon://group", percentage: "sap-icon://pie-chart", attribute: "sap-icon://filter",
    rule: "sap-icon://filter", "default": "sap-icon://arrow-right", off: "sap-icon://status-inactive",
    notFound: "sap-icon://question-mark",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // search hits and notification targets
    instance: "sap-icon://it-instance", flag: "sap-icon://flag", user: "sap-icon://person-placeholder",
    role: "sap-icon://role",
    // notification kinds
    flagExpired: "sap-icon://past", flagExpiring: "sap-icon://fob-watch", flagUnused: "sap-icon://pending",
    change: "sap-icon://edit", lockedUser: "sap-icon://locked", failedLogins: "sap-icon://alert"
  };

  /** Comparison signs of the attribute rules. */
  var OPERATOR_SIGNS = {
    equals: "=", notEquals: "≠", "in": "in", notIn: "not in", contains: "contains", startsWith: "starts with",
    endsWith: "ends with", greaterThan: ">", lessThan: "<"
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
  var GOOD_KPIS = ["enabledFlags", "evaluations"];
  var ERROR_KPIS = ["expiredFlags", "lockedUsers"];
  var CRITICAL_KPIS = ["unusedFlags", "warningsLast24h"];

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

    /** State of a flag for tables: an enabled, but expired temporary flag shows "expired". */
    flagStatus: function (state, expired) {
      return state !== "archived" && bool(expired) ? "expired" : state || "";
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

    /** NumericContent colour of a KPI: expired flags and locks stand out. */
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

    /** Share of enabled flags of an instance in percent (ProgressIndicator). */
    share: function (part, total) {
      var t = num(total);
      return t ? Math.round(100 * (num(part) || 0) / t) : 0;
    },

    /** "3 / 4" */
    ratio: function (part, total) {
      return integer.format(num(part) || 0) + " / " + integer.format(num(total) || 0);
    },

    /** Readable condition of a rule from its members (the backend sends "summary" as well). */
    ruleText: function (ruleType, identifiers, percentage, attribute, operator, values) {
      var list = Array.isArray(values) ? values.join(", ") : values || "";
      if (ruleType === "identifiers") {
        return Array.isArray(identifiers) ? identifiers.join(", ") : identifiers || "";
      }
      if (ruleType === "percentage") {
        return integer.format(num(percentage) || 0) + " %";
      }
      if (ruleType === "attribute") {
        return (attribute || "?") + " " + (OPERATOR_SIGNS[operator] || operator || "") + " " + list;
      }
      return "";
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

    /** Pretty print a JSON text (log details, JSON variations); the text itself if it is no JSON. */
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
