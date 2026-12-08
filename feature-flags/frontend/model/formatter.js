sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var decimal = NumberFormat.getFloatInstance({ groupingEnabled: true, maxFractionDigits: 1 });

  /** Status value → sap.ui.core.ValueState / IndicationColor */
  var STATES = {
    // conditions, actions, subscriptions
    enabled: "Success", disabled: "Warning", snoozed: "Information",
    // events
    unmatched: "None", delivered: "Success", pending: "Information", partial: "Warning", undelivered: "Error",
    // deliveries
    failed: "Error",
    // severities (events, audit log)
    info: "None", notice: "Information", warning: "Warning", error: "Error", fatal: "Error",
    // categories
    notification: "Information", alert: "Warning", exception: "Error"
  };

  var ICONS = {
    enabled: "sap-icon://status-positive", disabled: "sap-icon://status-inactive", snoozed: "sap-icon://bed",
    unmatched: "sap-icon://less", delivered: "sap-icon://accept", pending: "sap-icon://pending",
    partial: "sap-icon://status-critical", undelivered: "sap-icon://error", failed: "sap-icon://error",
    info: "sap-icon://hint", notice: "sap-icon://message-information", warning: "sap-icon://message-warning",
    error: "sap-icon://message-error", fatal: "sap-icon://alert",
    notification: "sap-icon://bell", alert: "sap-icon://alert", exception: "sap-icon://error",
    // action types (channels)
    store: "sap-icon://inbox", email: "sap-icon://email", webhook: "sap-icon://chain-link",
    slack: "sap-icon://discussion", msTeams: "sap-icon://group", serviceNow: "sap-icon://wrench",
    pagerDuty: "sap-icon://call", jira: "sap-icon://task"
  };

  /** Comparison signs of the condition predicates (the backend's expression uses them as well). */
  var PREDICATE_SIGNS = {
    equals: "=", notEquals: "≠", contains: "contains", notContains: "does not contain", startsWith: "starts with",
    endsWith: "ends with", lessThan: "<", greaterThan: ">", exists: "exists", notExists: "does not exist"
  };

  /**
   * A number from a binding: OData V4 property bindings take their type from
   * $metadata, so composite bindings hand formatters the formatted text
   * ("6,000" for Edm.Int64, "1.234" in German); null for empty values.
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

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["activeSubscriptions", "enabledActions", "storedEvents"];
  var ERROR_KPIS = ["failedDeliveries", "criticalEventsLast24h", "lockedUsers"];
  var CRITICAL_KPIS = ["unmatchedEvents", "pendingDeliveries", "snoozedSubscriptions", "warningsLast24h"];

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_pagerDuty", "enum_greaterThan"), the value itself if unknown. */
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
      var n = num(value);
      return n === null ? "" : integer.format(n);
    },

    /** NumericContent colour of a KPI: failures, critical events and locks stand out. */
    kpiColor: function (kpi, value) {
      var n = num(value);
      if (kpi === "deliveryRatePercent") {
        return n === null ? "Neutral" : n >= 95 ? "Good" : n >= 80 ? "Critical" : "Error";
      }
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

    /**
     * State of a subscription: enabled, disabled or snoozed (enabled, but
     * paused until snoozedUntil). active comes as boolean (targetType any).
     */
    subscriptionState: function (state, active, snoozedUntil) {
      if (state === "enabled" && !active && snoozedUntil) {
        return "snoozed";
      }
      return state || "";
    },

    /** "3 / 4 delivered", for an event: delivered and all deliveries; empty without deliveries. */
    deliveryProgress: function (delivered, total) {
      var t = num(total);
      if (!t) {
        return "";
      }
      return integer.format(num(delivered) || 0) + " / " + integer.format(t);
    },

    /** Share of the delivered deliveries in percent (ProgressIndicator). */
    deliveryPercent: function (delivered, total) {
      var t = num(total);
      return t ? Math.round(100 * (num(delivered) || 0) / t) : 0;
    },

    /** ProgressIndicator state of an event: failures red, pending blue, all delivered green. */
    deliveryState: function (failed, pending) {
      return num(failed) ? "Error" : num(pending) ? "Information" : "Success";
    },

    /** Readable condition from its members: "severity > warning", "tag env = prod", "region exists". */
    conditionText: function (propertyKey, tagKey, predicate, value) {
      if (!propertyKey) {
        return "";
      }
      var property = propertyKey === "tag" ? "tag " + (tagKey || "?") : propertyKey;
      var sign = PREDICATE_SIGNS[predicate] || predicate || "";
      return predicate === "exists" || predicate === "notExists" ? property + " " + sign
        : property + " " + sign + " " + (value === undefined || value === null ? "" : value);
    },

    /** Minutes as a duration: 15 → "15 min", 60 → "1 h", 1440 → "1 d". */
    minutes: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      if (n >= 1440 && n % 1440 === 0) {
        return integer.format(n / 1440) + " d";
      }
      if (n >= 60 && n % 60 === 0) {
        return integer.format(n / 60) + " h";
      }
      return integer.format(n) + " min";
    },

    /** Destination of an action shortened for tables: the host of a URL, the addresses of a mail action. */
    destination: function (type, destination) {
      if (!destination) {
        return "";
      }
      var match = /^https?:\/\/([^/:?#]+)/i.exec(String(destination));
      return match ? match[1] : String(destination);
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

    /** Pretty print a JSON text (log details, hash/list values); the text itself if it is no JSON. */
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
    }
  };
});
