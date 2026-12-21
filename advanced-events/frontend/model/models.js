sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** Value lists of the selects: the domain enumerations of the backend (domain/enumerations/event_mesh.d). */
  var LISTS = {
    brokerStates: ["provisioning", "running", "stopped", "updating", "degraded", "failed", "decommissioned"],
    serviceTypes: ["standard", "premium", "enterprise", "developer"],
    serviceClasses: ["standardKilo", "standardMega", "developerKilo", "enterpriseKilo", "enterpriseMega", "enterpriseGiga"],
    cloudProviders: ["sap", "aws", "azure", "gcp", "onPremise"],
    queueTypes: ["durable", "nonDurable", "temporary"],
    accessTypes: ["exclusive", "nonExclusive"],
    queueStates: ["active", "inactive", "shuttingDown", "pendingDelete"],
    permissions: ["noAccess", "readOnly", "consume", "modifyTopic", "delete"],
    topicStates: ["active", "inactive", "pendingDelete"],
    subscriptionStates: ["active", "suspended", "pendingDelete"],
    subscriptionTypes: ["queueBased", "direct", "topicEndpoint"],
    deliveryModes: ["persistent", "nonPersistent", "direct"],
    messageStates: ["pending", "delivered", "acknowledged", "rejected", "expired", "deadLettered"],
    priorities: ["low", "normal", "high", "urgent"],
    schemaFormats: ["json", "avro", "protobuf", "xml", "asyncapi"],
    schemaStates: ["draft", "active", "deprecated", "retired"],
    applicationTypes: ["publisher", "subscriber", "both"],
    applicationStates: ["registered", "active", "suspended", "deregistered"],
    protocols: ["smf", "mqtt", "amqp", "rest", "jms", "websocket"],
    bridgeStates: ["provisioning", "active", "inactive", "degraded", "failed"],
    bridgeTypes: ["mesh", "vpn", "rest", "kafka", "jms"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /**
   * The entity sets of the mesh: search hit type, list page, title of one
   * object, edit dialog and the member shown as a text block.
   */
  var ENTITIES = {
    BrokerServices: { type: "broker", route: "brokers", title: "broker", dialog: "broker" },
    Queues: { type: "queue", route: "queues", title: "queue", dialog: "queue" },
    Topics: { type: "topic", route: "topics", title: "topic", dialog: "topic" },
    Subscriptions: { type: "subscription", route: "subscriptions", title: "subscription", dialog: "subscription" },
    EventMessages: { type: "message", route: "messages", title: "message", dialog: "", content: "payload" },
    EventSchemas: { type: "schema", route: "schemas", title: "schema", dialog: "schema", content: "schemaContent" },
    EventApplications: { type: "application", route: "applications", title: "application", dialog: "application" },
    MeshBridges: { type: "bridge", route: "bridges", title: "bridge", dialog: "bridge" }
  };

  /** Attributes whose values are enumerations (translated in the details). */
  var ENUM_ATTRIBUTES = ["status", "serviceType", "serviceClass", "cloudProvider", "queueType", "accessType", "permission",
    "subscriptionType", "deliveryMode", "priority", "format", "applicationType", "protocol", "bridgeType"];

  /** References and the member with the name of what they refer to. */
  var REFERENCES = { brokerServiceId: "brokerName", queueId: "queueName", topicId: "topicName", schemaId: "schemaName",
    subscriptionId: "subscriptionName", applicationId: "applicationName", publisherId: "publisherName",
    deadMessageQueue: "deadMessageQueueName", sourceServiceId: "sourceName", targetServiceId: "targetName" };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    LISTS: LISTS,
    ENTITIES: ENTITIES,
    ENUM_ATTRIBUTES: ENUM_ATTRIBUTES,

    /** The entity of a search hit or notification type ("queue"), or undefined. */
    entityOf: function (type) {
      return Object.keys(ENTITIES).map(function (set) { return ENTITIES[set]; })
        .filter(function (e) { return e.type === type; })[0];
    },

    /** Members of a row for the details: no text blocks, no empty values, names instead of their ids. */
    detailMembers: function (row) {
      return Object.keys(row).filter(function (name) {
        var value = row[name];
        if (name.charAt(0) === "@" || /Text$/.test(name) || name === "payload" || name === "schemaContent" || name === "tenantId") {
          return false;
        }
        if (value === null || value === undefined || value === "" || (Array.isArray(value) && value.length === 0)) {
          return false;
        }
        return !(REFERENCES[name] && row[REFERENCES[name]]);
      });
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /** The filters of the list pages (property → value). */
    emptyFilters: function () {
      return {
        brokers: { status: "", cloudProvider: "" },
        queues: { brokerServiceId: "", status: "" },
        topics: { brokerServiceId: "", status: "" },
        subscriptions: { brokerServiceId: "", status: "" },
        messages: { brokerServiceId: "", queueId: "", status: "", priority: "" },
        schemas: { format: "", status: "" },
        applications: { brokerServiceId: "", applicationType: "", status: "" },
        bridges: { status: "" }
      };
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs) with the
     * defaults of the backend. Topic lists are edited one per line, the
     * roles of a user and the scopes of a role as text "a, b". Passwords
     * are write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // the mesh (Manage)
        broker: { id: "", name: "", description: "", status: "running", serviceType: "standard",
          serviceClass: "standardKilo", cloudProvider: "sap", region: "", datacenter: "", version: "", msgVpnName: "",
          maxConnections: 250, maxQueueDepth: 0, maxMessageSize: 1048576, smfUri: "", mqttUri: "", amqpUri: "",
          restUri: "", webSocketUri: "", adminUrl: "", edit: false },
        queue: { id: "", brokerServiceId: "", name: "", description: "", queueType: "durable", accessType: "exclusive",
          status: "active", maxMsgSpoolUsage: 100, maxBindCount: 1000, maxMsgSize: 1048576, maxRedeliveryCount: 5,
          maxTtl: 0, deadMessageQueue: "", owner: "", permission: "noAccess", ingressEnabled: true, egressEnabled: true,
          edit: false },
        topic: { id: "", brokerServiceId: "", schemaId: "", name: "", description: "", status: "active", topicString: "",
          maxMessageSize: 1048576, publishEnabled: true, subscribeEnabled: true, edit: false },
        subscription: { id: "", brokerServiceId: "", topicId: "", queueId: "", applicationId: "", name: "",
          description: "", status: "active", subscriptionType: "queueBased", deliveryMode: "persistent", topicFilter: "",
          selector: "", maxRedeliveryCount: 5, maxTtl: 0, edit: false },
        schema: { id: "", name: "", description: "", format: "json", status: "draft", version: "1.0.0",
          schemaContent: "", applicationDomainId: "", shared: false, edit: false },
        application: { id: "", brokerServiceId: "", name: "", description: "", status: "active", applicationType: "both",
          applicationDomainId: "", clientUsername: "", clientProfile: "", aclProfile: "", version: "", protocol: "smf",
          publishTopics: "", subscribeTopics: "", webhookUrl: "", maxConnections: 10, edit: false },
        bridge: { id: "", sourceServiceId: "", targetServiceId: "", name: "", description: "", status: "active",
          bridgeType: "mesh", remoteAddress: "", remoteVpnName: "", topicSubscriptions: "", queueBindings: "",
          tlsEnabled: true, compressedDataEnabled: false, maxTtl: 0, retryCount: 0, retryDelay: 3, edit: false },
        // messaging (Publish)
        publish: { destination: "topic", brokerServiceId: "", topicString: "", queueId: "", publisherId: "",
          contentType: "application/json", priority: "normal", deliveryMode: "persistent", timeToLive: 0,
          correlationId: "", replyTo: "", payload: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxBrokers: "", maxQueues: "", maxMessagesPerDay: "", maxUsers: "",
          edit: false }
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
        filters: this.emptyFilters(),
        logSeverity: "",
        logCategory: "",
        // the details dialog
        details: { set: "", id: "", dialog: "", status: "", title: "", rows: [], content: "", contentLabel: "" },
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

    /** Path of an entity with a string key: "/Queues('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
