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
    // repositories, tenants
    active: "Success", inactive: "None", maintenance: "Warning", error: "Error", failed: "Error", suspended: "Error",
    // documents
    draft: "Information", obsolete: "Warning", archived: "None",
    // confidentiality
    "public": "Success", internal: "None", confidential: "Warning", strictlyConfidential: "Error",
    // permission levels
    read: "Information", write: "Success", "delete": "Warning", all: "Error",
    // plans
    free: "None", standard: "Information", enterprise: "Success",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "Information", warning: "Warning"
  };

  var ICONS = {
    active: "sap-icon://status-positive", inactive: "sap-icon://status-inactive", error: "sap-icon://error",
    maintenance: "sap-icon://wrench", suspended: "sap-icon://pause", draft: "sap-icon://edit",
    obsolete: "sap-icon://past", archived: "sap-icon://inbox",
    info: "sap-icon://hint", warning: "sap-icon://message-warning",
    // confidentiality
    confidential: "sap-icon://locked", strictlyConfidential: "sap-icon://shield",
    // document types
    generic: "sap-icon://document", contract: "sap-icon://signature", invoice: "sap-icon://receipt",
    specification: "sap-icon://technical-object", drawing: "sap-icon://drawing-tool", report: "sap-icon://manager-insight",
    policy: "sap-icon://official-service", image: "sap-icon://picture",
    // repository types
    managed: "sap-icon://database", sharepoint: "sap-icon://share-2", googleWorkspace: "sap-icon://cloud",
    openText: "sap-icon://documents", s4hanaDms: "sap-icon://sap-box", external: "sap-icon://chain-link",
    other: "sap-icon://question-mark",
    // folder types
    standard: "sap-icon://folder-blank", system: "sap-icon://folder", inbox: "sap-icon://inbox",
    // principal types
    user: "sap-icon://person-placeholder", group: "sap-icon://group", role: "sap-icon://role", everyone: "sap-icon://world",
    // search hits and notification targets
    repository: "sap-icon://database", folder: "sap-icon://folder-blank", document: "sap-icon://document-text",
    permission: "sap-icon://key", file: "sap-icon://document",
    tenant: "sap-icon://building", log: "sap-icon://activity-items",
    // notification kinds
    repositoryError: "sap-icon://disconnected", capacity: "sap-icon://performance", expired: "sap-icon://history",
    expiring: "sap-icon://appointment-2", checkedOut: "sap-icon://locked", checkedOutOthers: "sap-icon://past",
    quota: "sap-icon://performance", suspendedTenant: "sap-icon://locked", change: "sap-icon://edit",
    lockedUser: "sap-icon://locked", failedLogins: "sap-icon://alert"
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

  /** "512 B", "2.4 KB", "1 MB", "3.2 GB" */
  function bytesText(n) {
    if (n < 1024) {
      return integer.format(n) + " B";
    }
    if (n < 1048576) {
      return decimal.format(n / 1024) + " KB";
    }
    return n < 1073741824 ? decimal.format(n / 1048576) + " MB" : decimal.format(n / 1073741824) + " GB";
  }

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["activeRepositories", "activeDocuments", "checkInsLast24h"];
  var ERROR_KPIS = ["failedRepositories", "lockedUsers"];
  var CRITICAL_KPIS = ["expiringDocuments", "checkedOutDocuments", "logWarningsLast24h"];

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_active", "enum_sharepoint"), the value itself if unknown. */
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

    /** "512 B", "2.4 KB", "1 MB", "3.2 GB" */
    bytes: function (value) {
      var n = num(value);
      return n === null ? "" : bytesText(n);
    },

    /** "12 MB / 1 GB" or "12 MB / ∞" (usage of a repository against its capacity; 0: unlimited). */
    capacity: function (used, limit) {
      var l = num(limit);
      return bytesText(num(used) || 0) + " / " + (l && l > 0 ? bytesText(l) : "∞");
    },

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
