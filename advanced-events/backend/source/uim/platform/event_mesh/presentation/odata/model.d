/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): the resources of the mesh Read /
/// Manage; messages Read / Manage (published by the PublishMessage action
/// only, scope Publish); users, roles, the audit log and the tenants Admin.
/// The properties of the mesh follow the entities at compile time (labels:
/// catalog keys "field.…"). Password fields are write-only; computed values
/// (names, counts) are marked as such. Times are Edm.DateTimeOffset.
module uim.platform.event_mesh.presentation.odata.model;

import std.traits : FieldNameTuple;
import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.eventmesh";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("roles" + "rolesText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

/// The attributes every entity has (see audited).
private enum string[] commonAttributes = ["id", "tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy"];

/// Label of a property: the field text of the catalog, else its name in words.
private string labelOf(string name) {
  auto key = "field." ~ name;
  auto text = catalogText("en", key);
  return text == key ? statisticLabel(name) : text;
}

/// An entity set with the attributes of an entity.
private ODataEntitySetDef entity(E)(ODataServiceModel m, string set, string type, string label) {
  auto s = m.entitySet(set, type).property("id", Edm.string_, label, false);
  static foreach (name; FieldNameTuple!E) {
    static if (!commonAttributes.canFind(name)) {
      {
        alias M = typeof(__traits(getMember, E, name));
        enum api = apiName(name);
        static if (is(M == bool))
          s.property(api, Edm.boolean, labelOf(api));
        else static if (is(M == long) && api.endsWith("At"))
          s.property(api, Edm.dateTimeOffset, labelOf(api));
        else static if (is(M == long))
          s.property(api, Edm.int32, labelOf(api));
        else static if (is(M == string[]))
          listed(s, api, labelOf(api));
        else // text, enumeration or reference
          s.property(api, Edm.string_, labelOf(api));
      }
    }
  }
  return s;
}

/// Computed names of references.
private ODataEntitySetDef names(ODataEntitySetDef set, string[] properties...) {
  foreach (p; properties)
    set.property(p, Edm.string_, statisticLabel(p)).computed(p);
  return set;
}

/// Computed counts.
private ODataEntitySetDef counts(ODataEntitySetDef set, string[] properties...) {
  foreach (p; properties)
    set.property(p, Edm.int32, statisticLabel(p)).computed(p);
  return set;
}

ODataServiceModel eventMeshModel() {
  auto m = new ODataServiceModel(odataNamespace, "EventMeshService", "Advanced Event Mesh");
  // ── event mesh ──────────────────────────────────────────────────────────
  audited(counts(entity!BrokerService(m, "BrokerServices", "BrokerService", "Broker Service"), "queues", "topics",
      "subscriptions", "applications", "openMessages"))
    .writable()
    .titled("Broker Service", "Broker Services", "name", "description")
    .columns("name", "status", "serviceType", "cloudProvider", "region", "queues", "topics", "openMessages")
    .filters("status", "serviceType", "cloudProvider", "region")
    .scopes(readScope, manageScope);
  audited(counts(names(entity!EventQueue(m, "Queues", "EventQueue", "Queue"), "brokerName", "deadMessageQueueName"),
      "openMessages", "spoolPercent", "subscriptions"))
    .writable()
    .titled("Queue", "Queues", "name", "description")
    .columns("name", "brokerName", "status", "queueType", "openMessages", "spoolPercent", "subscriptions")
    .filters("brokerServiceId", "status", "queueType", "accessType")
    .scopes(readScope, manageScope);
  audited(counts(names(entity!Topic(m, "Topics", "Topic", "Topic"), "brokerName", "schemaName"), "subscriptions"))
    .writable()
    .titled("Topic", "Topics", "name", "topicString")
    .columns("name", "topicString", "brokerName", "status", "schemaName", "subscriptions")
    .filters("brokerServiceId", "status", "schemaId")
    .scopes(readScope, manageScope);
  audited(names(entity!EventSubscription(m, "Subscriptions", "EventSubscription", "Subscription")
      .computed("messageCount", "lastMessageAt"), "brokerName", "topicName", "queueName", "applicationName"))
    .writable()
    .titled("Subscription", "Subscriptions", "name", "topicFilter")
    .columns("name", "topicFilter", "brokerName", "queueName", "status", "messageCount", "lastMessageAt")
    .filters("brokerServiceId", "status", "subscriptionType", "queueId")
    .scopes(readScope, manageScope);
  audited(names(entity!EventMessage(m, "EventMessages", "EventMessage", "Message"), "brokerName", "queueName",
      "subscriptionName", "publisherName"))
    .writable(false, false, true)
    .titled("Message", "Messages", "topicString", "status")
    .columns("publishedAt", "topicString", "brokerName", "queueName", "status", "priority", "payloadBytes")
    .filters("brokerServiceId", "queueId", "subscriptionId", "status", "priority")
    .scopes(readScope, manageScope);
  audited(counts(entity!EventSchema(m, "EventSchemas", "EventSchema", "Event Schema"), "topics"))
    .writable()
    .titled("Event Schema", "Event Schemas", "name", "version")
    .columns("name", "version", "format", "status", "shared", "topics")
    .filters("format", "status")
    .scopes(readScope, manageScope);
  audited(counts(names(entity!EventApplication(m, "EventApplications", "EventApplication", "Event Application"),
      "brokerName"), "subscriptions"))
    .writable()
    .titled("Event Application", "Event Applications", "name", "description")
    .columns("name", "brokerName", "applicationType", "protocol", "status", "subscriptions")
    .filters("brokerServiceId", "applicationType", "protocol", "status")
    .scopes(readScope, manageScope);
  audited(names(entity!MeshBridge(m, "MeshBridges", "MeshBridge", "Mesh Bridge"), "sourceName", "targetName"))
    .writable()
    .titled("Mesh Bridge", "Mesh Bridges", "name", "description")
    .columns("name", "sourceName", "targetName", "bridgeType", "status", "topicSubscriptionsText")
    .filters("sourceServiceId", "targetServiceId", "bridgeType", "status")
    .scopes(readScope, manageScope);
  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxBrokers", Edm.int32, "Max. Broker Services")
      .property("maxQueues", Edm.int32, "Max. Queues")
      .property("maxMessagesPerDay", Edm.int32, "Max. Messages per Day")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("brokerQuota", Edm.int32, "Broker Quota")
      .property("queueQuota", Edm.int32, "Queue Quota")
      .property("messageQuota", Edm.int32, "Message Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("brokers", Edm.int32, "Broker Services")
      .property("queues", Edm.int32, "Queues")
      .property("users", Edm.int32, "Users")
      .computed("brokerQuota", "queueQuota", "messageQuota", "userQuota", "brokers", "queues", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "brokers", "queues", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("PublishResult").property("publicationId", Edm.string_, "Publication")
    .property("delivered", Edm.int32, "Delivered").property("rejected", Edm.int32, "Rejected")
    .property("brokers", Edm.int32, "Brokers").property("messageIds", Edm.string_, "Messages");
  m.complexType("PurgeQueueResult").property("queueId", Edm.string_, "Queue").property("messages", Edm.int32, "Messages");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("PublishMessage", "PublishResult").parameter("brokerServiceId").parameter("topicId").parameter("topicString")
    .parameter("queueId").parameter("publisherId").parameter("correlationId").parameter("contentType")
    .parameter("payload", Edm.string_, false).parameter("deliveryMode").parameter("priority").parameter("replyTo")
    .parameter("timeToLive", Edm.int32).labelled("Publish").requires(publishScope);
  m.action("ReceiveMessage", "EventMessage").parameter("queueId").parameter("subscriptionId").labelled("Receive")
    .requires(publishScope);
  m.action("AcknowledgeMessage", "EventMessage").parameter("id", Edm.string_, false).labelled("Acknowledge")
    .requires(publishScope);
  m.action("RejectMessage", "EventMessage").parameter("id", Edm.string_, false).labelled("Reject").requires(publishScope);
  m.action("PurgeQueue", "PurgeQueueResult").parameter("id", Edm.string_, false).labelled("Purge").requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = [FieldNameTuple!SeedResult];
enum string[] housekeepingResultNames = [FieldNameTuple!HousekeepingResult];

/// "publicationsLast24h" → "Publications (24 h)", "spoolPercent" → "Spool (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Percent": " (%)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
    }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  auto m = eventMeshModel();
  m.validate();
  assert(m.has("Queues") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Queues").propertyOf("openMessages").computed && !m.find("Queues").propertyOf("maxTtl").computed);
  assert(m.find("Subscriptions").propertyOf("messageCount").computed);
  assert(m.find("EventSchemas").propertyOf("version").label == "Version" && m.find("EventSchemas").propertyOf("shared").label == "Shared");
  assert(m.findAction("ReceiveMessage").returnEdmType == "uim.eventmesh.EventMessage");
  assert(statisticLabel("publicationsLast24h") == "Publications (24 h)" && statisticLabel("spoolPercent") == "Spool (%)");
}
