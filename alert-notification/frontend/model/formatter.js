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
    // plans, rules, bindings
    available: "Success", deprecated: "Warning", active: "Success", inactive: "Warning", revoked: "Error",
    allow: "Success", deny: "Error",
    // instances: running → Success, pending → Information, stopped → Warning, failed/gone → Error
    provisioning: "Information", updating: "Information", stopped: "Warning", failed: "Error", deleting: "Warning",
    deleted: "Error",
    // backups
    requested: "Information", running: "Information", completed: "Success",
    // log severities
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    available: "sap-icon://status-positive", deprecated: "sap-icon://past", active: "sap-icon://status-positive",
    inactive: "sap-icon://status-inactive", revoked: "sap-icon://cancel", allow: "sap-icon://accept",
    deny: "sap-icon://decline",
    provisioning: "sap-icon://process", updating: "sap-icon://synchronize", stopped: "sap-icon://stop",
    failed: "sap-icon://error", deleting: "sap-icon://delete", deleted: "sap-icon://decline",
    requested: "sap-icon://pending", running: "sap-icon://process", completed: "sap-icon://accept",
    // plan tiers
    free: "sap-icon://lab", basic: "sap-icon://product", standard: "sap-icon://database", premium: "sap-icon://favorite",
    // hyperscalers
    aws: "sap-icon://cloud", azure: "sap-icon://cloud", gcp: "sap-icon://cloud", alicloud: "sap-icon://cloud",
    // key types
    string: "sap-icon://text", hash: "sap-icon://table-view", list: "sap-icon://list", set: "sap-icon://group-2",
    zset: "sap-icon://sort", stream: "sap-icon://timeline",
    // backup kinds
    manual: "sap-icon://employee", scheduled: "sap-icon://appointment-2"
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

  function megabytesText(n) {
    return n >= 1024 ? decimal.format(n / 1024) + " GB" : integer.format(n) + " MB";
  }

  function kilobytesText(n) {
    return n >= 1024 ? megabytesText(n / 1024) : integer.format(n) + " KB";
  }

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["activeInstances", "activeBindings", "completedBackups", "availablePlans"];
  var ERROR_KPIS = ["failedInstances", "failedBackups", "lockedUsers"];
  var CRITICAL_KPIS = ["stoppedInstances", "expiringBindings", "warningsLast24h"];

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_provisioning", "enum_allkeys-lru"), the value itself if unknown. */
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

    /** NumericContent colour of a KPI: failures, stops, expiring bindings and locks stand out. */
    kpiColor: function (kpi, value) {
      var n = num(value);
      if (kpi === "hitRatePercent") {
        return n === null || n === 0 ? "Neutral" : n >= 80 ? "Good" : n >= 50 ? "Critical" : "Error";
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

    /** Megabytes: 512 → "512 MB", 2048 → "2 GB", 1536 → "1.5 GB"; empty for null. */
    memory: function (mb) {
      var n = num(mb);
      if (n === null) {
        return "";
      }
      return megabytesText(n);
    },

    /** Megabytes as gigabytes for a KPI tile with scale "GB": 2848 → "2.8". */
    gigabytes: function (mb) {
      var n = num(mb);
      return n === null ? "" : decimal.format(n / 1024);
    },

    /** "Redis 7.2 · TLS · HA · RDB+AOF" */
    instanceFeatures: function (version, tls, ha, persistence) {
      var parts = [version ? "Redis " + version : ""];
      if (tls) {
        parts.push("TLS");
      }
      if (ha) {
        parts.push("HA");
      }
      if (persistence && persistence !== "none") {
        parts.push(String(persistence).toUpperCase().replace("-", "+"));
      }
      return parts.filter(Boolean).join(" · ");
    },

    /** "HA · Persistence · 7 d backups" (the last part from an i18n pattern with {0}). */
    planFeatures: function (ha, persistence, backupDays, backupPattern) {
      var parts = [];
      if (ha) {
        parts.push("HA");
      }
      if (persistence) {
        parts.push("RDB/AOF");
      }
      var days = num(backupDays);
      if (days) {
        parts.push(String(backupPattern || "{0}").replace("{0}", integer.format(days)));
      }
      return parts.join(" · ");
    },

    /** Kilobytes: 1 → "1 KB", 2048 → "2 MB", 3145728 → "3 GB". */
    kilobytes: function (kb) {
      var n = num(kb);
      if (n === null) {
        return "";
      }
      return kilobytesText(n);
    },

    /** Bytes: 124 → "124 B", 2048 → "2 KB". */
    bytes: function (b) {
      var n = num(b);
      if (n === null) {
        return "";
      }
      return n >= 1024 ? decimal.format(n / 1024) + " KB" : integer.format(n) + " B";
    },

    /** Used memory of an instance: "1 KB of 2 GB". */
    memoryUsage: function (usedKb, memoryMb) {
      var used = num(usedKb);
      var size = num(memoryMb);
      if (size === null) {
        return "";
      }
      return kilobytesText(used || 0) + " / " + megabytesText(size);
    },

    /** Progress in percent as a number (ProgressIndicator), 0 if empty. */
    percent: function (value) {
      return num(value) || 0;
    },

    /** Usage colour: below 75 % fine, below 90 % critical, above error. */
    usageState: function (value) {
      var n = num(value) || 0;
      return n >= 90 ? "Error" : n >= 75 ? "Critical" : "Good";
    },

    /** "45 %" */
    percentText: function (value) {
      var n = num(value);
      return n === null ? "" : integer.format(n) + " %";
    },

    /** Remaining time to live: "∞" for keys without TTL, "29 min", "2 h 5 min", "3 d". */
    ttl: function (seconds) {
      var s = num(seconds);
      if (s === null || s < 0) {
        return "∞"; // the backend reports -1 for persistent keys
      }
      if (s < 60) {
        return s + " s";
      }
      if (s < 3600) {
        return Math.floor(s / 60) + " min";
      }
      if (s < 86400) {
        var m = Math.floor((s % 3600) / 60);
        return Math.floor(s / 3600) + " h" + (m ? " " + m + " min" : "");
      }
      return Math.floor(s / 86400) + " d";
    },

    /** "host:port" */
    endpoint: function (host, port) {
      if (!host) {
        return "";
      }
      return host + (port ? ":" + port : "");
    },

    /** Region and hyperscaler: "eu10 (AWS)" */
    location: function (region, hyperscaler) {
      if (!region) {
        return "";
      }
      return region + (hyperscaler ? " (" + String(hyperscaler).toUpperCase() + ")" : "");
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
