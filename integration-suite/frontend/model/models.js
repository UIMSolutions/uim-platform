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
    ["packages", "sap-icon://product", "design:packages"],
    ["flows", "sap-icon://process", "design:flows"],
    ["deployedFlows", "sap-icon://status-positive", "design:flows?flwRuntime=started"],
    ["failedDeployments", "sap-icon://status-error", "design:flows?flwRuntime=error"],
    ["flowsWithChanges", "sap-icon://edit", "design:flows?flwChanges=true"],
    ["mappings", "sap-icon://combine", "design:mappings"],
    ["messagesLast24h", "sap-icon://email", "monitor"],
    ["failedLast24h", "sap-icon://message-error", "monitor?msgStatus=failed"],
    ["openFailures", "sap-icon://alert", "monitor?msgRetry=true"],
    ["successRatePercent", "sap-icon://line-chart", "monitor"],
    ["meanDurationMs", "sap-icon://fob-watch", "monitor"],
    ["publishedApis", "sap-icon://internet-browser", "apis:proxies"],
    ["apiProducts", "sap-icon://product", "apis:products"],
    ["queuedMessages", "sap-icon://inbox", "eventmesh:queues"],
    ["fullQueues", "sap-icon://warning2", "eventmesh:queues"],
    ["subscriptions", "sap-icon://feeder-arrow", "eventmesh:subscriptions"],
    ["activePartners", "sap-icon://customer-and-supplier", "partners"],
    ["failingWebhooks", "sap-icon://chain-link", "integration:webhooks"],
    ["accounts", "sap-icon://key", "integration:accounts"],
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

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/integration.d). */
  var LISTS = {
    packageStates: ["draft", "released", "deprecated"],
    runtimeStates: ["notDeployed", "started", "error"],
    directions: ["inbound", "outbound", "bidirectional"],
    adapters: ["http", "soap", "rest", "odata", "idoc", "sftp", "jdbc", "jms", "amqp", "kafka", "mail", "as2",
      "successFactors", "ariba", "processDirect"],
    mappingStates: ["draft", "active", "deprecated"],
    standards: ["EDIFACT", "X12", "IDoc", "XML", "JSON", "CSV", "FixedLength", "HL7"],
    apiStates: ["draft", "published", "deprecated", "retired"],
    policies: ["verifyApiKey", "oauth", "quota", "spikeArrest", "responseCache", "cors", "jsonToXml", "xmlToJson",
      "threatProtection", "analytics"],
    environments: ["dev", "test", "prod"],
    queueStates: ["active", "suspended"],
    subscriptionStates: ["active", "inactive"],
    partnerTypes: ["customer", "supplier", "logisticsProvider", "bank", "subsidiary"],
    messageStates: ["completed", "failed", "retried", "cancelled"],
    channels: ["api", "ui", "cli", "demo"],
    webhookEvents: ["flow.deployed", "flow.undeployed", "flow.deploymentFailed", "message.failed", "message.completed",
      "package.released", "api.published", "api.retired", "queue.full"],
    accountStates: ["active", "revoked"],
    accountScopes: ["Read", "Operate", "Develop", "Configure"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). Lists (tags,
     * steps, policies, events, scopes, roles) are edited as text "a, b" (steps
     * one per line); numbers as text (empty: the backend's default).
     */
    emptyForms: function () {
      return {
        // design time (Develop)
        "package": { id: "", name: "", shortText: "", description: "", version: "1.0.0", vendor: "", category: "",
          tags: "", status: "draft", edit: false },
        flow: { id: "", packageId: "", name: "", description: "", version: "1.0.0", direction: "outbound",
          senderAdapter: "http", senderEndpoint: "", receiverAdapter: "http", receiverEndpoint: "", mappingId: "",
          steps: "", timeoutSeconds: "60", edit: false },
        mapping: { id: "", packageId: "", name: "", description: "", version: "1.0.0", status: "draft",
          sourceStandard: "XML", targetStandard: "JSON", sourceSchema: "", targetSchema: "", mappingExpression: "",
          edit: false },
        // runtime (Operate)
        send: { flowId: "", number: "", payload: "", sender: "", correlationId: "" },
        publish: { topic: "", payload: "" },
        // API management (Develop)
        apiProxy: { id: "", name: "", title: "", description: "", version: "1.0.0", basePath: "", targetEndpoint: "",
          policies: "verifyApiKey, quota", tags: "", status: "draft", edit: false },
        apiProduct: { id: "", name: "", title: "", description: "", apiProxyIds: "", environments: "prod",
          oauthScopes: "", quotaPerMinute: "", isPublic: false, status: "draft", edit: false },
        // event mesh (Develop)
        queue: { id: "", name: "", description: "", status: "active", maxMessages: "10000", maxMessageSizeKb: "1024",
          retentionHours: "168", deadMessageQueueId: "", edit: false },
        subscription: { id: "", queueId: "", name: "", topicPattern: "", status: "active", edit: false },
        // B2B (Develop)
        partner: { id: "", name: "", description: "", partnerType: "customer", standard: "EDIFACT", identifier: "",
          identifierScheme: "GLN", country: "", contactName: "", contactEmail: "", agreements: "", active: true,
          edit: false },
        // integration of other systems (Configure)
        webhook: { id: "", name: "", description: "", url: "", events: "message.failed, flow.deploymentFailed",
          active: true, edit: false },
        account: { id: "", name: "", description: "", scopes: "Read, Operate", status: "active", expiresAt: "",
          edit: false },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxFlows: "", maxMessagesPerDay: "", maxApiProxies: "", edit: false }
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
        pkgStatus: "",
        flwPackage: "",
        flwRuntime: "",
        flwChanges: "",
        mapPackage: "",
        msgStatus: "",
        msgFlow: "",
        msgRetry: "",
        apiStatus: "",
        subQueue: "",
        prtType: "",
        accStatus: "",
        logSeverity: "",
        logCategory: "",
        // the result of the last event publication
        published: null,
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

    /** Path of an entity with a string key: "/IntegrationFlows('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
