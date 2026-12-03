sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview. */
  var KPIS = ["activeTeams", "validMembers", "functions", "activeContexts", "activeRules", "activeDefinitions",
    "determinationsLast24h", "failedDeterminationsLast24h", "users", "lockedUsers", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend). */
  var LISTS = {
    teamStatuses: ["active", "inactive", "archived"],
    memberRoles: ["responsible", "accountable", "consulted", "informed"],
    functionStatuses: ["active", "inactive"],
    contextStatuses: ["active", "inactive"],
    ruleTypes: ["directAssignment", "teamBased", "businessRule", "hierarchical"],
    ruleStatuses: ["active", "inactive", "draft"],
    definitionStatuses: ["active", "inactive"],
    assignmentScopes: ["global", "regional", "site"],
    determinationStatuses: ["success", "noAgentFound", "error"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    LISTS: LISTS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (agents, functionIds, roles, scopes) are edited as text.
     */
    emptyForms: function () {
      return {
        category: { id: "", name: "", description: "", code: "", edit: false },
        teamType: { id: "", name: "", description: "", code: "", categoryId: "", edit: false },
        team: { id: "", name: "", description: "", teamTypeId: "", categoryId: "", parentTeamId: "", status: "active",
          scope: "global", scopeValue: "", email: "", edit: false },
        member: { id: "", teamId: "", userId: "", displayName: "", email: "", functionId: "", role: "responsible",
          validFrom: "", validTo: "", edit: false },
        "function": { id: "", name: "", description: "", code: "", status: "active", edit: false },
        context: { id: "", name: "", description: "", objectType: "", namespace: "", status: "active", edit: false },
        rule: { id: "", contextId: "", name: "", description: "", ruleType: "teamBased", status: "active", priority: 100,
          teamId: "", agents: "", functionIds: "", roles: "", expression: "", maxLevels: 3, edit: false },
        definition: { id: "", contextId: "", name: "", description: "", ruleId: "", teamId: "", status: "active",
          scope: "global", scopeValue: "", priority: 100, validFrom: "", validTo: "", functionIds: "", edit: false },
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** The determination form: context (or object type), object, attributes, roles and the time of a simulation. */
    emptyDetermination: function () {
      return { contextId: "", objectType: "", objectId: "", attributes: "{\n  \"region\": \"EMEA\"\n}", roles: "",
        at: "", result: null };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, profile. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        memberTeam: "",
        memberRole: "",
        context: "",
        logContext: "",
        logStatus: "",
        logSeverity: "",
        logCategory: "",
        determination: this.emptyDetermination(),
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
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

    /** The attributes of a determination: a JSON object text, "" if empty; throws on invalid JSON. */
    attributes: function (text) {
      var t = String(text || "").trim();
      if (!t) {
        return "";
      }
      var parsed = JSON.parse(t);
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        throw new Error("object expected");
      }
      return JSON.stringify(parsed);
    },

    /** Path of an entity with a string key: "/Teams('t')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
