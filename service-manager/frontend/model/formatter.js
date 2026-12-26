sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var decimal = NumberFormat.getFloatInstance({ groupingEnabled: true, maxFractionDigits: 1 });

  /** Status value → sap.ui.core.ValueState */
  var STATES = {
    // instances, bindings
    created: "Success", creating: "Information", updating: "Information", deleting: "Warning",
    failed: "Error", orphaned: "Error",
    // operations
    succeeded: "Success", inProgress: "Information", pending: "Information",
    // brokers, platforms, offerings, tenants
    active: "Success", inactive: "None", suspended: "Warning", registrationFailed: "Error",
    available: "Success", deprecated: "Warning", removed: "Error",
    // pricing of service plans, plans of tenants
    free: "Success", paid: "Information", beta: "Warning", standard: "Information", enterprise: "Success",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    // search hits and notification targets
    platform: "sap-icon://it-host", broker: "sap-icon://connected", offering: "sap-icon://course-book",
    plan: "sap-icon://course-book", instance: "sap-icon://product", binding: "sap-icon://chain-link",
    operation: "sap-icon://activity-items", label: "sap-icon://tag",
    tenant: "sap-icon://building", user: "sap-icon://person-placeholder", role: "sap-icon://role",
    log: "sap-icon://activity-items",
    // notification kinds
    brokerFailed: "sap-icon://disconnected", instanceFailed: "sap-icon://error", operationsFailed: "sap-icon://alert",
    quota: "sap-icon://gauge", suspendedTenant: "sap-icon://locked", change: "sap-icon://edit",
    lockedUser: "sap-icon://locked", failedLogins: "sap-icon://alert"
  };

  /** Icon of a status: by its state. */
  var STATE_ICONS = {
    Success: "sap-icon://sys-enter-2", Error: "sap-icon://error", Warning: "sap-icon://alert",
    Information: "sap-icon://synchronize"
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
  var GOOD_KPIS = ["readyInstances", "activeBrokers"];
  var ERROR_KPIS = ["failedInstances", "failedBrokers"];
  var CRITICAL_KPIS = ["failedOperations"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    statusIcon: function (value) {
      return STATE_ICONS[STATES[value]] || "";
    },

    /** Value → translated text ("enum_inProgress"); unknown ones are split ("cloudFoundry" → "Cloud Foundry"). */
    enumText: function (value) {
      if (value === undefined || value === null || value === "") {
        return "";
      }
      var bundle = this && this.getOwnerComponent ? this.getOwnerComponent().getModel("i18n").getResourceBundle() : null;
      var key = "enum_" + value;
      if (bundle && bundle.hasText && bundle.hasText(key)) {
        return bundle.getText(key);
      }
      var spaced = String(value).replace(/([a-z0-9])([A-Z])/g, "$1 $2");
      return spaced.charAt(0).toUpperCase() + spaced.slice(1);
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

    /** A limit: "10" or "∞" (0: unlimited). */
    limit: function (value) {
      var n = num(value);
      return n && n > 0 ? integer.format(n) : "∞";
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
