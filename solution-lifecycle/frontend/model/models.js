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
    ["openSituations", "sap-icon://alert", "situations?sitStatus=open"],
    ["inProgressSituations", "sap-icon://process", "situations?sitStatus=inProgress"],
    ["escalatedSituations", "sap-icon://high-priority", "situations?sitStatus=escalated"],
    ["overdueSituations", "sap-icon://past", "situations?sitOverdue=true"],
    ["criticalSituations", "sap-icon://error", "situations?sitSeverity=critical"],
    ["unassignedSituations", "sap-icon://employee-rejections", "situations?sitAssigned=none"],
    ["situationsLast24h", "sap-icon://add-activity", "situations"],
    ["resolvedLast24h", "sap-icon://sys-enter-2", "situations?sitStatus=resolved"],
    ["autoResolvedSituations", "sap-icon://robot", "situations?sitResolution=automatic"],
    ["automationPercent", "sap-icon://line-chart", "rules"],
    ["avgResolutionHours", "sap-icon://history", "situations?sitStatus=resolved"],
    ["activeTemplates", "sap-icon://document-text", "templates?tplStatus=active"],
    ["draftTemplates", "sap-icon://edit", "templates?tplStatus=draft"],
    ["activeRules", "sap-icon://decision", "rules?ruleStatus=active"],
    ["ruleExecutions", "sap-icon://media-play", "rules"],
    ["activeActions", "sap-icon://action", "actions?actStatus=active"],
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

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/). */
  var LISTS = {
    categories: ["financial", "logistics", "procurement", "production", "sales", "humanResources", "maintenance", "quality",
      "compliance", "custom"],
    situationSeverities: ["low", "medium", "high", "critical"],
    templateStates: ["draft", "active", "inactive"],
    situationStates: ["open", "inProgress", "escalated", "resolved", "dismissed"],
    resolutions: ["none", "manual", "automatic", "dismissed"],
    actionTypes: ["notification", "email", "apiCall", "webhook", "workflowTrigger", "dataUpdate", "approval", "script"],
    activeStates: ["active", "inactive"],
    conditionOperators: ["always", "equals", "notEquals", "contains", "startsWith", "greaterThan", "lessThan",
      "greaterOrEqual", "lessOrEqual", "isEmpty", "isNotEmpty"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** Next states of a situation (domain rule canTransition of the backend). */
  var TRANSITIONS = {
    open: ["inProgress", "escalated", "resolved", "dismissed"],
    inProgress: ["open", "escalated", "resolved", "dismissed"],
    escalated: ["inProgress", "resolved", "dismissed"],
    resolved: ["open"],
    dismissed: ["open"]
  };

  /** Operators that compare with no value. */
  var NO_VALUE_OPERATORS = ["always", "isEmpty", "isNotEmpty"];

  /** Placeholders of the target per action type (the backend checks URLs and e-mail addresses). */
  var TARGET_HINTS = {
    notification: "paula.processor",
    email: "purchasing@example.com",
    apiCall: "https://s4.example.com/sap/opu/odata4/…",
    webhook: "https://hooks.example.com/teams/on-call",
    workflowTrigger: "wf-reorder-material",
    dataUpdate: "batch-status",
    approval: "credit-management",
    script: "scripts/recalculate"
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    /** Next states of a situation ("escalated" → inProgress, resolved, dismissed); the backend has the last word. */
    nextStatuses: function (status) {
      return (TRANSITIONS[status] || []).slice();
    },

    /** Closed situations (resolved, dismissed) are read-only until they are reopened. */
    isClosed: function (status) {
      return status === "resolved" || status === "dismissed";
    },

    /** Whether a condition operator compares with a value ("always" and "isEmpty" do not). */
    needsValue: function (operator) {
      return NO_VALUE_OPERATORS.indexOf(operator) < 0;
    },

    /** The example of a target for an action type. */
    targetHint: function (actionType) {
      return TARGET_HINTS[actionType] || "";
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
        // automation; situationTemplateName: shown when the template is fixed
        template: { id: "", name: "", description: "", category: "custom", severity: "medium", entityType: "",
          sourceSystem: "", resolutionHours: "24", labels: "", edit: false },
        situation: { id: "", situationTemplateId: "", situationTemplateName: "", name: "", description: "", entityId: "",
          contextData: "", severity: "", assignedTo: "", edit: false },
        action: { id: "", name: "", description: "", actionType: "notification", target: "", parameters: "",
          requiresConfirmation: false, status: "active", edit: false },
        rule: { id: "", situationTemplateId: "", situationTemplateName: "", actionId: "", name: "", description: "",
          conditionField: "", conditionOperator: "always", conditionValue: "", priority: "100", autoResolve: false,
          status: "active", edit: false },
        // processing of situations; number: the name of the situation in the dialog title and the toast
        assign: { id: "", number: "", user: "" },
        resolve: { id: "", number: "", actionId: "", message: "" },
        escalate: { id: "", number: "", message: "" },
        dismiss: { id: "", number: "", message: "" },
        situationStatus: { id: "", number: "", current: "", status: "", message: "", choices: [] },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxSolutions: "", maxSubscriptions: "", maxUsers: "", edit: false }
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
        routeArgs: {},
        // filters
        tplCategory: "",
        tplSeverity: "",
        tplStatus: "",
        sitStatus: "",
        sitSeverity: "",
        sitTemplate: "",
        sitAssigned: "",
        sitResolution: "",
        sitOverdue: "",
        actType: "",
        actStatus: "",
        ruleStatus: "",
        ruleTemplate: "",
        ruleAction: "",
        logSeverity: "",
        logCategory: "",
        // the template page and the choices of the situation, rule and resolve dialogs
        template: { id: "" },
        templateChoices: [],
        actionChoices: [],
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

    /** Path of an entity with a string key: "/SituationTemplates('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
