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
    // hosts, tenants
    active: "Success", suspended: "Error",
    // applications
    deployed: "Success", draft: "Information", undeployed: "None",
    // versions (active: see above)
    deprecated: "Warning", archived: "None",
    // deployments
    succeeded: "Success", failed: "Error", deploy: "Success", rollback: "Warning", undeploy: "None",
    // visibility, authentication of routes
    "public": "Information", "private": "None", none: "Warning", xsuaa: "Success", basic: "Information",
    // plans of hosts and tenants
    "app-host": "Information", "app-runtime": "None", free: "None", standard: "Information", enterprise: "Success",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    active: "sap-icon://status-positive", suspended: "sap-icon://locked", failed: "sap-icon://error",
    deployed: "sap-icon://sys-enter-2", draft: "sap-icon://edit", undeployed: "sap-icon://cancel",
    deprecated: "sap-icon://history", archived: "sap-icon://inbox", succeeded: "sap-icon://accept",
    deploy: "sap-icon://shipping-status", rollback: "sap-icon://undo", undeploy: "sap-icon://cancel",
    "public": "sap-icon://globe", "private": "sap-icon://locked",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // search hits and notification targets
    host: "sap-icon://it-host", app: "sap-icon://product", version: "sap-icon://tag", route: "sap-icon://journey-arrive",
    file: "sap-icon://document", deployment: "sap-icon://shipping-status",
    tenant: "sap-icon://building", user: "sap-icon://person-placeholder", role: "sap-icon://role",
    log: "sap-icon://activity-items",
    // notification kinds
    hostSuspended: "sap-icon://locked", hostFull: "sap-icon://gauge", deploymentFailed: "sap-icon://error",
    routeBroken: "sap-icon://disconnected", quota: "sap-icon://gauge", suspendedTenant: "sap-icon://locked",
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
  var GOOD_KPIS = ["deployedApps", "deploymentsLast24h", "cacheHitPercent"];
  var ERROR_KPIS = ["failedDeploymentsLast24h", "brokenRoutes", "lockedUsers"];
  var CRITICAL_KPIS = ["suspendedHosts", "draftVersions", "logWarningsLast24h"];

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

    /** "orders 1.1.0" — an application with its active version (or only its name). */
    appVersion: function (name, code) {
      return [name, code].filter(Boolean).join(" ");
    },

    /** "/orders → orders" — a route with its target application. */
    routeText: function (source, appName) {
      return (source || "/") + (appName ? " → " + appName : "");
    },

    /** "1.0.0 → 1.1.0" of a deployment (only the new version for the first one). */
    versionChange: function (previous, current) {
      return previous && previous !== current ? previous + " → " + (current || "—") : (current || "—");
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
      if (n < 1024 * 1024) {
        return decimal.format(n / 1024) + " KB";
      }
      if (n < 1024 * 1024 * 1024) {
        return decimal.format(n / 1024 / 1024) + " MB";
      }
      return decimal.format(n / 1024 / 1024 / 1024) + " GB";
    },

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
