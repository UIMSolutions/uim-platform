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
    // customers
    pending: "Warning", active: "Success", locked: "Error", disabled: "None",
    // sessions, consents
    expired: "None", revoked: "Error", granted: "Success", outdated: "Warning", withdrawn: "Error", missing: "None",
    // providers, screen sets, applications, tenants
    inactive: "None", draft: "Information", published: "Success", archived: "None", suspended: "Error",
    // plans
    free: "None", standard: "Information", enterprise: "Success",
    // password strength
    basic: "Warning", medium: "Information", strong: "Success",
    // notification priorities, severities of the audit log
    high: "Error", low: "Information",
    info: "None", warning: "Warning", error: "Error"
  };

  var ICONS = {
    // customers and sessions
    pending: "sap-icon://pending", active: "sap-icon://status-positive", locked: "sap-icon://locked",
    disabled: "sap-icon://status-inactive", expired: "sap-icon://past", revoked: "sap-icon://sys-cancel-2",
    // consents
    granted: "sap-icon://accept", outdated: "sap-icon://history", withdrawn: "sap-icon://decline",
    // how customers registered and log in
    site: "sap-icon://world", social: "sap-icon://share-2", federation: "sap-icon://shield", admin: "sap-icon://employee",
    "import": "sap-icon://upload", password: "sap-icon://key",
    // identity provider types
    google: "sap-icon://world", facebook: "sap-icon://share-2", apple: "sap-icon://iphone",
    linkedin: "sap-icon://business-card", microsoft: "sap-icon://windows-doors", twitter: "sap-icon://discussion",
    saml: "sap-icon://shield", oidc: "sap-icon://chain-link",
    // states
    inactive: "sap-icon://status-inactive", draft: "sap-icon://edit", published: "sap-icon://upload-to-cloud",
    suspended: "sap-icon://locked",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // customer actions
    registered: "sap-icon://add-employee", verified: "sap-icon://email-read", verificationSent: "sap-icon://email",
    loginSucceeded: "sap-icon://visits", loginFailed: "sap-icon://alert", unlocked: "sap-icon://unlocked",
    logout: "sap-icon://log", sessionRevoked: "sap-icon://sys-cancel-2", passwordChanged: "sap-icon://key",
    passwordResetRequested: "sap-icon://request", passwordReset: "sap-icon://key", profileUpdated: "sap-icon://edit",
    statusChanged: "sap-icon://switch-views", consentGranted: "sap-icon://accept", consentWithdrawn: "sap-icon://decline",
    identityLinked: "sap-icon://chain-link", identityUnlinked: "sap-icon://broken-link", dataExported: "sap-icon://download",
    // search hits and notification targets
    customer: "sap-icon://customer", customers: "sap-icon://customer", identity: "sap-icon://chain-link",
    provider: "sap-icon://shield", screenSet: "sap-icon://screen-split-three", policy: "sap-icon://policy",
    statement: "sap-icon://document-text", events: "sap-icon://activity-items", account: "sap-icon://key",
    tenant: "sap-icon://building", user: "sap-icon://person-placeholder", role: "sap-icon://role",
    log: "sap-icon://activity-items",
    // notification kinds
    lockedCustomer: "sap-icon://locked", customerLoginFailures: "sap-icon://alert",
    pendingVerification: "sap-icon://email", outdatedConsents: "sap-icon://history",
    inactiveProvider: "sap-icon://shield", expiringAccount: "sap-icon://fob-watch", quota: "sap-icon://gauge",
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

  /** "850 ms", "12.5 s", "3 min 20 s", "2 h 5 min" (duration of a session). */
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
  var GOOD_KPIS = ["activeCustomers", "registrationsLast24h", "loginsLast24h", "activeSessions", "grantedConsents",
    "activeIdentityProviders", "publishedScreenSets"];
  var ERROR_KPIS = ["failedLoginsLast24h", "lockedCustomers", "lockedUsers", "suspendedTenants"];
  var CRITICAL_KPIS = ["pendingCustomers", "pendingConsents", "warningsLast24h"];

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

    /** NumericContent colour of a KPI: failures, locks and pending work stand out. */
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

    /** "Ada Lovelace" or the e-mail address if the customer has no name. */
    customerName: function (fullName, email) {
      return fullName && String(fullName).trim() ? fullName : (email || "");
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
