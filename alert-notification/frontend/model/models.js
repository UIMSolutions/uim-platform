sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview (without the admin figures). */
  var KPIS = ["eventsLast24h", "criticalEventsLast24h", "unmatchedEvents", "deliveryRatePercent", "pendingDeliveries",
    "failedDeliveries", "storedEvents", "activeSubscriptions", "snoozedSubscriptions", "enabledActions", "conditions"];

  /** KPIs only administrators see (the backend counts users and the audit log). */
  var ADMIN_KPIS = ["users", "lockedUsers", "warningsLast24h"];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/alert.d). */
  var LISTS = {
    categories: ["notification", "alert", "exception"],
    severities: ["info", "notice", "warning", "error", "fatal"],
    eventStatuses: ["unmatched", "delivered", "pending", "partial", "undelivered"],
    propertyKeys: ["eventType", "category", "severity", "subject", "body", "region", "resourceName", "resourceType",
      "resourceInstance", "tag"],
    predicates: ["equals", "notEquals", "contains", "notContains", "startsWith", "endsWith", "lessThan", "greaterThan",
      "exists", "notExists"],
    actionTypes: ["store", "email", "webhook", "slack", "msTeams", "serviceNow", "pagerDuty", "jira"],
    states: ["enabled", "disabled"],
    deliveryStatuses: ["pending", "delivered", "failed"]
  };

  /** Predicates without a value (the property or tag is present or not). */
  var NO_VALUE = ["exists", "notExists"];

  /** Action types whose destination is a URL (the others: e-mail addresses; store: none). */
  var URL_TYPES = ["webhook", "slack", "msTeams", "serviceNow", "pagerDuty", "jira"];

  /** Snooze durations offered in minutes (the backend allows up to 30 days). */
  var SNOOZE_MINUTES = [15, 60, 240, 480, 1440, 10080];

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    NO_VALUE: NO_VALUE,
    URL_TYPES: URL_TYPES,
    SNOOZE_MINUTES: SNOOZE_MINUTES,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (conditions and actions of a subscription, tags, labels,
     * roles, scopes) are edited as text "a, b"; numbers as texts of the inputs.
     */
    emptyForms: function () {
      return {
        // routing configuration (Configure)
        condition: { id: "", name: "", description: "", propertyKey: "severity", tagKey: "", predicate: "equals",
          propertyValue: "", mandatory: false, labels: "", edit: false },
        action: { id: "", name: "", description: "", type: "email", state: "enabled", destination: "",
          fallbackActionId: "", labels: "", edit: false },
        subscription: { id: "", name: "", description: "", conditionIds: "", actionIds: "", state: "enabled",
          labels: "", edit: false },
        // events (Produce) and the routing preview (Read)
        event: { eventType: "", category: "notification", severity: "info", subject: "", body: "", region: "",
          resourceName: "", resourceType: "", resourceInstance: "", tags: "", preview: null },
        // snooze a subscription (Operate)
        snooze: { id: "", number: "", minutes: "60", until: "" },
        // identity and access management (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, profile. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      lists.snoozeMinutes = items(SNOOZE_MINUTES.map(String));
      // event filter: "critical" stands for error or fatal (the critical events of the KPI)
      lists.severityFilters = items(["critical"].concat(LISTS.severities));
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        eventSeverity: "",
        eventCategory: "",
        eventStatus: "",
        conditionProperty: "",
        actionType: "",
        actionState: "",
        subscriptionState: "",
        deliveryStatus: "",
        deliveryAction: "",
        deliverySubscription: "",
        deliveryEvent: "",
        deliveryContext: "",
        logSeverity: "",
        logCategory: "",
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

    /**
     * Tags of an event: "env=prod, team=ops" or lines → ["env=prod", "team=ops"];
     * a bare key ("urgent") is a tag without value.
     */
    tags: function (text) {
      return this.list(text).map(function (t) {
        var i = t.indexOf("=");
        return i < 0 ? t : t.substring(0, i).trim() + "=" + t.substring(i + 1).trim();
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

    /** Path of an entity with a string key: "/Conditions('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
