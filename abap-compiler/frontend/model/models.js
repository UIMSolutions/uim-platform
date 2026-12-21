sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page[:tab] or page?filter=value, see Overview.onKpiPress).
   */
  var KPIS = [
    ["programs", "sap-icon://syntax", "programs"],
    ["reports", "sap-icon://document-text", "programs?progType=report"],
    ["classPools", "sap-icon://tree", "programs?progType=classPool"],
    ["compiledPrograms", "sap-icon://status-positive", "programs?progState=succeeded"],
    ["failedPrograms", "sap-icon://status-negative", "programs?progState=failed"],
    ["notCompiledPrograms", "sap-icon://status-inactive", "programs?progState=notCompiled"],
    ["sourceLines", "sap-icon://text-align-left", "programs"],
    ["jobs", "sap-icon://process", "jobs"],
    ["jobsLast24h", "sap-icon://history", "jobs"],
    ["failedJobsLast24h", "sap-icon://error", "jobs?jobStatus=failed"],
    ["errorsLast24h", "sap-icon://message-error", "jobs?jobStatus=failed"],
    ["warningsLast24h", "sap-icon://message-warning", "jobs"],
    ["successRatePercent", "sap-icon://line-chart", "jobs"],
    ["changesLast24h", "sap-icon://edit", "notifications"]
  ];

  /** KPIs only administrators see (the backend counts users, tenants and the audit log). */
  var ADMIN_KPIS = [
    ["users", "sap-icon://employee", "admin:users"],
    ["lockedUsers", "sap-icon://locked", "admin:users"],
    ["roles", "sap-icon://role", "admin:roles"],
    ["tenants", "sap-icon://building", "admin:tenants"],
    ["logWarningsLast24h", "sap-icon://message-warning", "admin:logs"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/abap.d). */
  var LISTS = {
    programTypes: ["report", "include", "modulePool", "functionGroup", "classPool", "interfacePool", "subroutinePool",
      "typePool"],
    compileStates: ["notCompiled", "succeeded", "failed"],
    jobStates: ["succeeded", "failed"],
    severities: ["error", "warning", "info"],
    originalLanguages: ["EN", "DE"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** The first statement of a new program per type (ABAP-S00x: the introductory statement). */
  var TEMPLATES = {
    report: "REPORT {name}.\n\nSTART-OF-SELECTION.\n  WRITE / 'Hello'.\n",
    include: "*&---------------------------------------------------------------------*\n*& Include {name}\n*&---------------------------------------------------------------------*\n",
    modulePool: "PROGRAM {name}.\n",
    functionGroup: "FUNCTION-POOL {name}.\n",
    classPool: "CLASS {name} DEFINITION PUBLIC FINAL CREATE PUBLIC.\n  PUBLIC SECTION.\n    METHODS run.\nENDCLASS.\n\nCLASS {name} IMPLEMENTATION.\n  METHOD run.\n  ENDMETHOD.\nENDCLASS.\n",
    interfacePool: "INTERFACE {name} PUBLIC.\n  METHODS run.\nENDINTERFACE.\n",
    subroutinePool: "PROGRAM {name}.\n\nFORM run.\nENDFORM.\n",
    typePool: "TYPE-POOL {name}.\n"
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    TEMPLATES: TEMPLATES,

    /** The source template of a program type with its name ("" for unknown types). */
    template: function (type, name) {
      var t = TEMPLATES[type] || "";
      return t.replace(/\{name\}/g, String(name || "").toLowerCase() || "zprogram");
    },

    /** Program name from a file name ("zuim_hello.abap" → "ZUIM_HELLO"). */
    nameOf: function (fileName) {
      return String(fileName || "").replace(/\.[^.]*$/, "").replace(/[^A-Za-z0-9_\/]/g, "_").toUpperCase().slice(0, 40);
    },

    /** Diagnostics of a job: the JSON text of the OData row → array (empty on errors). */
    diagnostics: function (value) {
      if (Array.isArray(value)) {
        return value;
      }
      try {
        var list = JSON.parse(value || "[]");
        return Array.isArray(list) ? list : [];
      } catch (e) {
        return [];
      }
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). The roles of a
     * user and the scopes of a role are edited as text "a, b". Passwords are
     * write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // programs (Develop): the source is edited on the program page, the dialog creates and renames
        program: { id: "", name: "", title: "", programType: "report", language: "EN", packageName: "$TMP",
          sourceCode: "", fileName: "", edit: false },
        // ad-hoc compilation (Compile): source that is not stored as a program
        compile: { sourceCode: "", programType: "report", programName: "", checkOnly: false },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxPrograms: "", maxCompilationsPerDay: "", maxUsers: "", edit: false }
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
        progType: "",
        progState: "",
        progPackage: "",
        jobStatus: "",
        jobProgram: "",
        logSeverity: "",
        logCategory: "",
        // the program page: the editor, the last job; the job page
        editor: { source: "", dirty: false, cursor: "" },
        job: null,
        diagnostics: [],
        // the result of an ad-hoc compilation (compile dialog)
        adHoc: null,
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

    /** A number input: "" → undefined (left to the backend); "250" → 250; anything else → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim();
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** Path of an entity with a string key: "/Programs('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
