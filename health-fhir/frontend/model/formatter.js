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
    // encounters, conditions, observations, prescriptions, medications
    planned: "Information", arrived: "Information", triaged: "Information", "in-progress": "Warning", onleave: "Information",
    finished: "Success", cancelled: "None", "entered-in-error": "Error", unknown: "None",
    recurrence: "Warning", relapse: "Warning", inactive: "None", remission: "Information", resolved: "Success",
    unconfirmed: "Warning", provisional: "Warning", differential: "Warning", confirmed: "Success", refuted: "None",
    registered: "Information", preliminary: "Warning", "final": "Success", amended: "Success", corrected: "Success",
    "on-hold": "Warning", completed: "Success", stopped: "None", draft: "Information",
    routine: "None", urgent: "Warning", asap: "Error", stat: "Error",
    // tenants
    active: "Success", suspended: "Error",
    // plans
    free: "None", standard: "Information", enterprise: "Success",
    // notification priorities, severities of the audit log
    high: "Error", medium: "Warning", low: "Information",
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    active: "sap-icon://status-positive", suspended: "sap-icon://locked",
    info: "sap-icon://hint", warning: "sap-icon://message-warning", error: "sap-icon://message-error",
    // search hits and notification targets
    patient: "sap-icon://person-placeholder", encounter: "sap-icon://stethoscope", condition: "sap-icon://physical-activity",
    observation: "sap-icon://measurement-document", medicationRequest: "sap-icon://pharmacy", practitioner: "sap-icon://doctor",
    organization: "sap-icon://building", medication: "sap-icon://pharmacy", tenant: "sap-icon://building",
    user: "sap-icon://employee", role: "sap-icon://role", log: "sap-icon://activity-items",
    // notification kinds
    criticalResult: "sap-icon://alert", expiredMedication: "sap-icon://pending", quota: "sap-icon://gauge",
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

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["activePatients"];
  var ERROR_KPIS = ["criticalObservationsLast7d", "lockedUsers", "expiredMedications"];
  var CRITICAL_KPIS = ["abnormalObservationsLast7d", "logWarningsLast24h"];

  /** "2026-12-21" (date only) or "2026", "2026-12" (partial FHIR dates); null for anything else. */
  var DATE_ONLY = /^(\d{4})(?:-(\d{2}))?(?:-(\d{2}))?$/;

  return {
    num: num,

    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_in-progress"), the value itself if unknown. */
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

    /**
     * A FHIR date or dateTime: dates (also partial: "1964", "1964-08") stay
     * dates and are not shifted by the time zone; dateTimes show date and time.
     */
    fhirDate: function (value) {
      if (!value) {
        return "";
      }
      var m = DATE_ONLY.exec(String(value));
      if (m) {
        if (!m[2]) {
          return m[1];
        }
        if (!m[3]) {
          return m[2] + "/" + m[1];
        }
        return date.format(new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? String(value) : dateTime.format(d);
    },

    /** Age in years of a birth date (today, or at "now" for tests); "" without a full year. */
    age: function (birthDate, now) {
      var m = DATE_ONLY.exec(String(birthDate || ""));
      if (!m) {
        return "";
      }
      var today = now instanceof Date ? now : new Date();
      var years = today.getFullYear() - Number(m[1]);
      var month = m[2] ? Number(m[2]) : 1;
      var day = m[3] ? Number(m[3]) : 1;
      if (today.getMonth() + 1 < month || (today.getMonth() + 1 === month && today.getDate() < day)) {
        years--;
      }
      return years >= 0 ? String(years) : "";
    },

    /** Reference range "4 – 6", "≥ 4", "≤ 6". */
    range: function (low, high) {
      var l = low === undefined || low === null ? "" : String(low);
      var h = high === undefined || high === null ? "" : String(high);
      if (l && h) {
        return l + " – " + h;
      }
      return l ? "≥ " + l : h ? "≤ " + h : "";
    },

    /** "Musterallee 1, 01234 Musterstadt, DE" */
    address: function (line, postalCode, city, state, country) {
      var place = [postalCode, city].filter(Boolean).join(" ");
      return [line, place, state, country].filter(Boolean).join(", ");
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
