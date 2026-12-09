sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview (without the admin figures). */
  var KPIS = ["applications", "productionApplications", "unscannedApplications", "components", "vulnerableComponents",
    "advisories", "exploitedAdvisories", "activeFindings", "criticalFindings", "highFindings", "mediumFindings",
    "lowFindings", "overdueFindings", "acceptedFindings", "falsePositives", "resolvedLast30Days", "meanDaysToResolve",
    "pendingExceptions", "approvedExceptions", "scansLast24h", "riskScore", "changesLast24h"];

  /** KPIs only administrators see (the backend counts users and the audit log). */
  var ADMIN_KPIS = ["users", "lockedUsers", "roles", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/vulnerability.d). */
  var LISTS = {
    environments: ["development", "test", "staging", "production"],
    criticalities: ["low", "medium", "high", "critical"],
    runtimes: ["java", "nodejs", "python", "go", "dotnet", "ruby", "d", "other"],
    ecosystems: ["maven", "npm", "pypi", "golang", "nuget", "rubygems", "cargo", "dub"],
    severities: ["critical", "high", "medium", "low", "none"],
    findingStates: ["open", "inProgress", "resolved", "accepted", "falsePositive"],
    exceptionStates: ["requested", "approved", "rejected", "expired", "revoked"],
    triggers: ["manual", "scheduled", "pipeline", "demo"]
  };

  /**
   * Status changes of a finding a user may choose (SetFindingStatus);
   * "accepted" is only reached through an approved exception.
   */
  var TRANSITIONS = {
    open: ["inProgress", "resolved", "falsePositive"],
    inProgress: ["open", "resolved", "falsePositive"],
    resolved: ["open"],
    falsePositive: ["open"],
    accepted: []
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    TRANSITIONS: TRANSITIONS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (labels, references, roles, scopes) are edited as text "a, b";
     * the components of an import one "name@version" per line.
     */
    emptyForms: function () {
      return {
        // inventory and vulnerability database (Configure)
        application: { id: "", name: "", description: "", environment: "development", criticality: "medium",
          runtime: "java", space: "", repository: "", owner: "", labels: "", edit: false },
        component: { id: "", applicationId: "", ecosystem: "maven", name: "", version: "", license: "", direct: true,
          edit: false },
        advisory: { id: "", title: "", description: "", severity: "", cvssScore: "", cvssVector: "", ecosystem: "maven",
          packageName: "", affectedVersions: "", fixedVersion: "", publishedAt: null, exploited: false, references: "",
          edit: false },
        // scanning (Scan)
        "import": { applicationId: "", number: "", ecosystem: "maven", components: "", replace: false, scan: true },
        // remediation (Remediate)
        finding: { id: "", number: "", assignee: "", dueAt: null, note: "", edit: true },
        status: { id: "", number: "", current: "open", status: "", note: "", choices: [] },
        exception: { id: "", findingId: "", number: "", justification: "", expiresAt: null, edit: false },
        decision: { id: "", number: "", decision: "approve", note: "", choices: [] },
        // identity and access management (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        // filters
        appEnvironment: "",
        appRisk: "",
        findingApp: "",
        findingSeverity: "",
        findingStatus: "",
        findingSpecial: "active",
        advisorySeverity: "",
        advisoryEcosystem: "",
        advisoryExploited: false,
        advisoryQuery: "",
        appFindingScope: "active",
        exceptionStatus: "",
        logSeverity: "",
        logCategory: "",
        // application page
        detail: {},
        // header
        search: { term: "", hits: [], busy: false },
        notifications: { items: [], unread: 0, loaded: false, error: "" },
        version: "",
        // user menu
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        settings: {},
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** One value per line (values may contain commas). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** Components of an import: one "name@version" (or "name version", "name:version" for npm) per line. */
    componentLines: function (text) {
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(function (s) {
        return s && s.charAt(0) !== "#";
      });
    },

    /** A number input: "1,5" / "1.5" → 1.5; "" → undefined (left to the backend); NaN → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim().replace(",", ".");
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** A date of a DatePicker (or an ISO text) → end of that day in UTC, "" for none (Edm.DateTimeOffset). */
    endOfDay: function (value) {
      if (!value) {
        return "";
      }
      var d = value instanceof Date ? value : new Date(value);
      if (isNaN(d.getTime())) {
        return "";
      }
      return new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate(), 23, 59, 59)).toISOString()
        .replace(".000Z", "Z");
    },

    /** Path of an entity with a string key: "/Applications('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
