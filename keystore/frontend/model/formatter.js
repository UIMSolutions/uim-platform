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
    // keystores, tenants
    active: "Success", disabled: "None", suspended: "Error",
    // validity of key entries and keystores
    valid: "Success", expiring: "Warning", expired: "Error", notYetValid: "Warning", unknown: "None",
    // resolution steps of the lookup
    found: "Success", missing: "None",
    // levels and plans
    account: "None", application: "Information", subscription: "Success",
    free: "None", standard: "Information", enterprise: "Success",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "None", warning: "Warning", error: "Error"
  };

  var ICONS = {
    // levels
    account: "sap-icon://building", application: "sap-icon://product", subscription: "sap-icon://customer",
    active: "sap-icon://status-positive", disabled: "sap-icon://status-inactive", suspended: "sap-icon://locked",
    valid: "sap-icon://sys-enter-2", expiring: "sap-icon://fob-watch", expired: "sap-icon://past",
    notYetValid: "sap-icon://pending", unknown: "sap-icon://question-mark",
    found: "sap-icon://sys-enter-2", missing: "sap-icon://less",
    // entry types
    trustedCertificate: "sap-icon://shield", certificate: "sap-icon://badge", privateKey: "sap-icon://locked",
    secretKey: "sap-icon://key",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // search hits and notification targets
    keystore: "sap-icon://key", entry: "sap-icon://attachment-zip-file", password: "sap-icon://shield",
    keyPassword: "sap-icon://shield", tenant: "sap-icon://building", user: "sap-icon://person-placeholder",
    role: "sap-icon://role", log: "sap-icon://activity-items",
    // notification kinds
    entryExpired: "sap-icon://past", entryExpiring: "sap-icon://fob-watch", keystoreDisabled: "sap-icon://status-inactive",
    quota: "sap-icon://gauge", suspendedTenant: "sap-icon://locked", change: "sap-icon://edit",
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

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["activeKeystores"];
  var ERROR_KPIS = ["expiredEntries", "lockedUsers"];
  var CRITICAL_KPIS = ["expiringEntries", "warningsLast24h", "disabledKeystores"];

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

    /** NumericContent colour of a KPI: expired entries and locks stand out, expiring ones warn. */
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

    /** "in 12 days", "3 days ago" (days left of a key entry); "" if unknown. */
    daysLeft: function (value) {
      var n = num(value);
      if (n === null) {
        return "";
      }
      var bundle = this && this.getOwnerComponent ? this.getOwnerComponent().getModel("i18n").getResourceBundle() : null;
      if (!bundle) {
        return String(n);
      }
      return n >= 0 ? bundle.getText("daysLeft", [n]) : bundle.getText("daysAgo", [-n]);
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

    /** "Expiring (in 9 days)", "Expired (12 days ago)", "Valid": the validity of a key entry. */
    validityText: function (validity, daysLeft) {
      var text = this && this.formatter ? this.formatter.enumText.call(this, validity) : String(validity || "");
      if (validity !== "expiring" && validity !== "expired") {
        return text;
      }
      var days = this && this.formatter ? this.formatter.daysLeft.call(this, daysLeft) : "";
      return days ? text + " (" + days + ")" : text;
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

    /** The details of a key entry as text lines (message box). Call with the controller as this. */
    entryDetails: function (e) {
      var line = function (key, value) {
        return this.text(key) + ": " + (value === undefined || value === null || value === "" ? "—" : value);
      }.bind(this);
      var f = this.formatter;
      return [
        line("colKeystore", e.keystoreName),
        line("colType", f.enumText.call(this, e.entryType)),
        line("colFormat", e.format ? String(e.format).toUpperCase() : ""),
        line("colAlgorithm", e.keyAlgorithm),
        line("colSubject", e.subject),
        line("colIssuer", e.issuer),
        line("colSerialNumber", e.serialNumber),
        line("colFingerprint", e.fingerprint),
        line("colChainLength", e.chainLength),
        line("colValidFrom", f.dateTime(e.validFrom)),
        line("colValidTo", f.dateTime(e.validTo)),
        line("colValidity", f.validityText.call(this, e.validity, e.daysLeft))
      ].join("\n");
    },

    /** Notification counter of the ShellBar: "" hides the badge. */
    badge: function (value) {
      var n = num(value);
      return n ? (n > 99 ? "99+" : String(n)) : "";
    }
  };
});
