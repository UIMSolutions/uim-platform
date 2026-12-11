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
    ["catalogs", "sap-icon://course-book", "catalogs"],
    ["commands", "sap-icon://process", "commands"],
    ["customCommands", "sap-icon://edit", "commands?cmdBuiltIn=false"],
    ["inputSets", "sap-icon://form", "commands"],
    ["executions", "sap-icon://activity-2", "executions"],
    ["runningExecutions", "sap-icon://busy", "executions?exeStatus=running"],
    ["waitingExecutions", "sap-icon://pending", "executions?exeStatus=waiting"],
    ["executionsLast24h", "sap-icon://history", "executions"],
    ["succeededLast24h", "sap-icon://sys-enter-2", "executions?exeStatus=succeeded"],
    ["failedLast24h", "sap-icon://error", "executions?exeStatus=failed"],
    ["successRatePercent", "sap-icon://line-chart", "executions"],
    ["meanDurationMs", "sap-icon://fob-watch", "executions"],
    ["schedules", "sap-icon://appointment-2", "schedules:schedules"],
    ["activeSchedules", "sap-icon://status-positive", "schedules:schedules"],
    ["triggers", "sap-icon://flag", "schedules:triggers"],
    ["activeTriggers", "sap-icon://status-positive", "schedules:triggers"],
    ["accounts", "sap-icon://key", "accounts"],
    ["changesLast24h", "sap-icon://edit", "notifications"]
  ];

  /** KPIs only administrators see (the backend counts users, tenants and the audit log). */
  var ADMIN_KPIS = [
    ["users", "sap-icon://employee", "admin:users"],
    ["lockedUsers", "sap-icon://locked", "admin:users"],
    ["roles", "sap-icon://role", "admin:roles"],
    ["tenants", "sap-icon://building", "admin:tenants"],
    ["warningsLast24h", "sap-icon://message-warning", "admin:logs"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/automation.d). */
  var LISTS = {
    executionStates: ["running", "waiting", "succeeded", "failed", "cancelled", "timedOut"],
    executionTriggers: ["manual", "schedule", "event", "retry"],
    scheduleKinds: ["recurring", "once"],
    scheduleStates: ["active", "paused", "completed"],
    accountStates: ["active", "revoked"],
    accountScopes: ["Read", "Execute", "Design", "Configure"],
    stepKinds: ["echo", "http", "condition", "command", "approval", "fail"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** A new command: one echo step, so that it runs right away. */
  var COMMAND_TEMPLATE = {
    parameters: "[\n  {\"key\": \"text\", \"required\": true, \"description\": \"Text to echo\"}\n]",
    steps: "[\n  {\"name\": \"echo\", \"kind\": \"echo\", \"config\": {\"text\": \"$(.execution.input.text)\"}}\n]",
    outputs: "[\n  {\"key\": \"text\", \"value\": \"$(.steps.echo.output.text)\"}\n]"
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    COMMAND_TEMPLATE: COMMAND_TEMPLATE,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). Labels, scopes
     * and roles are edited as text "a, b"; inputs, values and mappings one
     * "key=value" per line; definitions of commands as JSON texts.
     */
    emptyForms: function () {
      return {
        // content (Design)
        catalog: { id: "", name: "", description: "", version: "1.0.0", labels: "", edit: false },
        command: { id: "", catalogId: "", name: "", description: "", version: "1.0.0", labels: "",
          parameters: COMMAND_TEMPLATE.parameters, steps: COMMAND_TEMPLATE.steps, outputs: COMMAND_TEMPLATE.outputs,
          timeoutSeconds: "600", deprecated: false, edit: false },
        inputSet: { id: "", name: "", description: "", commandId: "", values: "", sensitiveKeys: "", edit: false },
        copy: { id: "", number: "", newId: "", catalogId: "" },
        "import": { content: "" },
        // operation (Execute)
        execute: { commandId: "", number: "", inputSetId: "", input: "", note: "", parameters: [] },
        decision: { id: "", number: "", decision: "approve", note: "", message: "" },
        cancel: { id: "", number: "", note: "" },
        event: { eventType: "", source: "", data: "{\n  \n}" },
        schedule: { id: "", name: "", description: "", commandId: "", inputSetId: "", input: "", kind: "recurring",
          cron: "0 6 * * *", runAt: "", edit: false },
        trigger: { id: "", name: "", description: "", eventType: "", source: "", condition: "", commandId: "",
          inputSetId: "", inputMapping: "", active: true, edit: false },
        // service accounts (Configure)
        account: { id: "", name: "", description: "", scopes: "Read, Execute", status: "active", expiresAt: "",
          edit: false },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxCommands: "", maxExecutionsPerDay: "", maxSchedules: "", edit: false }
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
        cmdCatalog: "",
        cmdBuiltIn: "",
        cmdApproval: "",
        exeStatus: "",
        exeTrigger: "",
        exeCommand: "",
        schStatus: "",
        accStatus: "",
        logSeverity: "",
        logCategory: "",
        // detail pages
        stepRuns: [],
        definition: { parameters: [], steps: [], outputs: [] },
        // the secret of a new service account (shown once)
        secret: { id: "", name: "", secret: "" },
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

    /** One value per line (values may contain commas: "message=a, b"). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** "key=value" lines → [{key, value}] (inputs, outputs, values). */
    pairs: function (text) {
      return this.lines(text).map(function (line) {
        var i = line.indexOf("=");
        return i < 0 ? { key: line, value: "" } : { key: line.substring(0, i).trim(), value: line.substring(i + 1).trim() };
      });
    },

    /** A JSON text → value; fallback if empty or invalid. */
    parseJson: function (text, fallback) {
      if (text === undefined || text === null || text === "") {
        return fallback;
      }
      if (typeof text !== "string") {
        return text;
      }
      try {
        return JSON.parse(text);
      } catch (e) {
        return fallback;
      }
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

    /** Path of an entity with a string key: "/Commands('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
