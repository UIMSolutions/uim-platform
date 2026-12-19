/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): packages, flows, mappings, API
/// proxies and products, queues, subscriptions and trading partners Read /
/// Develop; message logs Read / Configure (delete only: SendMessage creates
/// them); webhooks and service accounts Read / Configure; users, roles, the
/// audit log and the tenants Admin. Deploying, undeploying, sending,
/// retrying and cancelling messages, publishing events and purging queues
/// (Operate), testing webhooks, secrets, demo content and housekeeping
/// (Configure) are actions. Counts, names of referenced objects and runtime
/// states are computed. Times are Edm.DateTimeOffset; lists are string
/// collections. Passwords and secret hashes are never returned.
module uim.platform.integration_suite.presentation.odata.model;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.integrationsuite";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("tags" + "tagsText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel integrationSuiteModel() {
  auto m = new ODataServiceModel(odataNamespace, "IntegrationSuiteService", "Integration Suite");

  // ── integration content ─────────────────────────────────────────────────
  audited(listed(m.entitySet("IntegrationPackages", "IntegrationPackage")
      .property("id", Edm.string_, "Package", false)
      .property("name", Edm.string_, "Name", false)
      .property("shortText", Edm.string_, "Short Text")
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version")
      .property("vendor", Edm.string_, "Vendor")
      .property("category", Edm.string_, "Category"), "tags", "Tags")
      .property("status", Edm.string_, "Status")
      .property("flowCount", Edm.int32, "Flows")
      .property("deployedFlowCount", Edm.int32, "Deployed Flows")
      .property("mappingCount", Edm.int32, "Mappings")
      .computed("flowCount", "deployedFlowCount", "mappingCount"))
    .writable()
    .titled("Integration Package", "Integration Packages", "name", "shortText")
    .columns("name", "version", "category", "vendor", "status", "flowCount", "deployedFlowCount")
    .filters("status", "category", "vendor")
    .scopes(readScope, developScope);

  audited(listed(m.entitySet("IntegrationFlows", "IntegrationFlow")
      .property("id", Edm.string_, "Flow", false)
      .property("packageId", Edm.string_, "Package", false)
      .property("packageName", Edm.string_, "Package Name")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version")
      .property("direction", Edm.string_, "Direction")
      .property("senderAdapter", Edm.string_, "Sender Adapter")
      .property("senderEndpoint", Edm.string_, "Sender Endpoint")
      .property("receiverAdapter", Edm.string_, "Receiver Adapter")
      .property("receiverEndpoint", Edm.string_, "Receiver Endpoint")
      .property("mappingId", Edm.string_, "Mapping")
      .property("mappingName", Edm.string_, "Mapping Name"), "steps", "Steps")
      .property("timeoutSeconds", Edm.int32, "Timeout (s)")
      .property("runtimeStatus", Edm.string_, "Runtime Status")
      .property("deployedVersion", Edm.string_, "Deployed Version")
      .property("deployedAt", Edm.dateTimeOffset, "Deployed At")
      .property("deployedBy", Edm.string_, "Deployed By")
      .property("deploymentError", Edm.string_, "Deployment Error")
      .property("undeployedChanges", Edm.boolean, "Undeployed Changes")
      .property("messageCount", Edm.int32, "Messages")
      .property("failedMessageCount", Edm.int32, "Failed Messages")
      .property("lastMessageAt", Edm.dateTimeOffset, "Last Message")
      .computed("packageName", "mappingName", "runtimeStatus", "deployedVersion", "deployedAt", "deployedBy",
        "deploymentError", "undeployedChanges", "messageCount", "failedMessageCount", "lastMessageAt"))
    .writable()
    .titled("Integration Flow", "Integration Flows", "name", "packageName")
    .columns("name", "packageName", "version", "senderAdapter", "receiverAdapter", "runtimeStatus", "failedMessageCount")
    .filters("packageId", "runtimeStatus", "direction", "senderAdapter", "receiverAdapter", "undeployedChanges")
    .scopes(readScope, developScope);

  audited(m.entitySet("MessageMappings", "MessageMapping")
      .property("id", Edm.string_, "Mapping", false)
      .property("packageId", Edm.string_, "Package", false)
      .property("packageName", Edm.string_, "Package Name")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version")
      .property("status", Edm.string_, "Status")
      .property("sourceStandard", Edm.string_, "Source Format")
      .property("targetStandard", Edm.string_, "Target Format")
      .property("sourceSchema", Edm.string_, "Source Structure")
      .property("targetSchema", Edm.string_, "Target Structure")
      .property("mappingExpression", Edm.string_, "Mapping Rules")
      .property("ruleCount", Edm.int32, "Rules")
      .property("flowCount", Edm.int32, "Used By Flows")
      .computed("packageName", "ruleCount", "flowCount"))
    .writable()
    .titled("Message Mapping", "Message Mappings", "name", "packageName")
    .columns("name", "packageName", "sourceStandard", "targetStandard", "status", "ruleCount", "flowCount")
    .filters("packageId", "status", "sourceStandard", "targetStandard")
    .scopes(readScope, developScope);

  audited(m.entitySet("MessageLogs", "MessageLog")
      .property("id", Edm.string_, "Message", false)
      .property("flowId", Edm.string_, "Flow")
      .property("flowName", Edm.string_, "Flow Name")
      .property("packageId", Edm.string_, "Package")
      .property("flowVersion", Edm.string_, "Flow Version")
      .property("status", Edm.string_, "Status")
      .property("sender", Edm.string_, "Sender")
      .property("receiver", Edm.string_, "Receiver")
      .property("correlationId", Edm.string_, "Correlation ID")
      .property("sizeBytes", Edm.int64, "Size (Bytes)")
      .property("durationMs", Edm.int32, "Duration (ms)")
      .property("error", Edm.string_, "Error")
      .property("payload", Edm.string_, "Payload")
      .property("retryOf", Edm.string_, "Retry Of")
      .property("retriedBy", Edm.string_, "Retried By")
      .property("attempt", Edm.int32, "Attempt")
      .property("channel", Edm.string_, "Channel")
      .property("processedAt", Edm.dateTimeOffset, "Processed At")
      .property("canRetry", Edm.boolean, "Can Retry")
      .computed("flowName", "packageId", "canRetry"))
    .writable(false, false, true)
    .titled("Message", "Message Monitor", "correlationId", "flowName")
    .columns("processedAt", "flowName", "status", "correlationId", "sender", "durationMs", "attempt")
    .filters("status", "flowId", "packageId", "channel", "sender", "canRetry")
    .scopes(readScope, configureScope);

  // ── API management ──────────────────────────────────────────────────────
  audited(listed(listed(m.entitySet("ApiProxies", "ApiProxy")
      .property("id", Edm.string_, "API Proxy", false)
      .property("name", Edm.string_, "Name", false)
      .property("title", Edm.string_, "Title")
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version")
      .property("basePath", Edm.string_, "Base Path", false)
      .property("targetEndpoint", Edm.string_, "Target Endpoint", false), "policies", "Policies"), "tags", "Tags")
      .property("status", Edm.string_, "Status")
      .property("publishedAt", Edm.dateTimeOffset, "Published At")
      .property("live", Edm.boolean, "Live")
      .property("productCount", Edm.int32, "Products")
      .computed("publishedAt", "live", "productCount"))
    .writable()
    .titled("API Proxy", "API Proxies", "name", "basePath")
    .columns("name", "basePath", "version", "status", "policiesText", "productCount")
    .filters("status", "live")
    .scopes(readScope, developScope);

  audited(listed(listed(listed(m.entitySet("ApiProducts", "ApiProduct")
      .property("id", Edm.string_, "API Product", false)
      .property("name", Edm.string_, "Name", false)
      .property("title", Edm.string_, "Title")
      .property("description", Edm.string_, "Description"), "apiProxyIds", "API Proxies"), "environments",
      "Environments"), "oauthScopes", "OAuth Scopes")
      .property("quotaPerMinute", Edm.int32, "Quota / Minute")
      .property("isPublic", Edm.boolean, "Public")
      .property("status", Edm.string_, "Status")
      .property("apiCount", Edm.int32, "APIs")
      .computed("apiCount"))
    .writable()
    .titled("API Product", "API Products", "name", "title")
    .columns("name", "title", "status", "apiCount", "quotaPerMinute", "isPublic")
    .filters("status", "isPublic")
    .scopes(readScope, developScope);

  // ── event mesh ──────────────────────────────────────────────────────────
  audited(m.entitySet("MessageQueues", "MessageQueue")
      .property("id", Edm.string_, "Queue", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("maxMessages", Edm.int32, "Capacity")
      .property("maxMessageSizeKb", Edm.int32, "Max. Message Size (KB)")
      .property("retentionHours", Edm.int32, "Retention (h)")
      .property("deadMessageQueueId", Edm.string_, "Dead Message Queue")
      .property("messageCount", Edm.int32, "Messages")
      .property("enqueuedTotal", Edm.int32, "Enqueued")
      .property("discardedTotal", Edm.int32, "Discarded")
      .property("lastEnqueuedAt", Edm.dateTimeOffset, "Last Event")
      .property("fillPercent", Edm.int32, "Fill Level (%)")
      .property("full", Edm.boolean, "Full")
      .property("subscriptionCount", Edm.int32, "Subscriptions")
      .computed("messageCount", "enqueuedTotal", "discardedTotal", "lastEnqueuedAt", "fillPercent", "full",
        "subscriptionCount"))
    .writable()
    .titled("Queue", "Queues", "name", "description")
    .columns("name", "status", "messageCount", "maxMessages", "fillPercent", "subscriptionCount", "lastEnqueuedAt")
    .filters("status", "full")
    .scopes(readScope, developScope);

  audited(m.entitySet("TopicSubscriptions", "TopicSubscription")
      .property("id", Edm.string_, "Subscription", false)
      .property("queueId", Edm.string_, "Queue", false)
      .property("queueName", Edm.string_, "Queue Name")
      .property("name", Edm.string_, "Name", false)
      .property("topicPattern", Edm.string_, "Topic Pattern", false)
      .property("status", Edm.string_, "Status")
      .property("matchedTotal", Edm.int32, "Matched Events")
      .property("lastMatchedAt", Edm.dateTimeOffset, "Last Match")
      .computed("queueName", "matchedTotal", "lastMatchedAt"))
    .writable()
    .titled("Topic Subscription", "Topic Subscriptions", "name", "topicPattern")
    .columns("name", "topicPattern", "queueName", "status", "matchedTotal", "lastMatchedAt")
    .filters("queueId", "status")
    .scopes(readScope, developScope);

  // ── B2B ─────────────────────────────────────────────────────────────────
  audited(listed(m.entitySet("TradingPartners", "TradingPartner")
      .property("id", Edm.string_, "Partner", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("partnerType", Edm.string_, "Partner Type")
      .property("standard", Edm.string_, "Message Standard")
      .property("identifier", Edm.string_, "Identifier")
      .property("identifierScheme", Edm.string_, "Identifier Scheme")
      .property("country", Edm.string_, "Country")
      .property("contactName", Edm.string_, "Contact")
      .property("contactEmail", Edm.string_, "Contact E-Mail"), "agreements", "Agreements")
      .property("active", Edm.boolean, "Active"))
    .writable()
    .titled("Trading Partner", "Trading Partners", "name", "identifier")
    .columns("name", "partnerType", "standard", "identifier", "country", "active")
    .filters("partnerType", "standard", "country", "active")
    .scopes(readScope, developScope);

  // ── integration of other systems ────────────────────────────────────────
  audited(listed(m.entitySet("Webhooks", "Webhook")
      .property("id", Edm.string_, "Webhook", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("url", Edm.string_, "URL", false), "events", "Events")
      .property("active", Edm.boolean, "Active")
      .property("deliveries", Edm.int32, "Deliveries")
      .property("failures", Edm.int32, "Failures")
      .property("consecutiveFailures", Edm.int32, "Failures In A Row")
      .property("failing", Edm.boolean, "Failing")
      .property("lastDeliveryAt", Edm.dateTimeOffset, "Last Delivery")
      .property("lastStatus", Edm.int32, "Last Status")
      .property("lastError", Edm.string_, "Last Error")
      .computed("deliveries", "failures", "consecutiveFailures", "failing", "lastDeliveryAt", "lastStatus", "lastError"))
    .writable()
    .titled("Webhook", "Webhooks", "name", "url")
    .columns("name", "url", "eventsText", "active", "failing", "lastDeliveryAt", "lastStatus")
    .filters("active", "failing")
    .scopes(readScope, configureScope);

  audited(listed(m.entitySet("ServiceAccounts", "ServiceAccount")
      .property("id", Edm.string_, "Client ID", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("status", Edm.string_, "Status")
      .property("expiresAt", Edm.string_, "Expires")
      .property("secretHint", Edm.string_, "Secret")
      .property("secretCreatedAt", Edm.dateTimeOffset, "Secret Created")
      .property("lastUsedAt", Edm.dateTimeOffset, "Last Used")
      .property("usable", Edm.boolean, "Usable")
      .property("secret", Edm.string_, "New Secret")
      .computed("secretHint", "secretCreatedAt", "lastUsedAt", "usable", "secret"))
    .writable()
    .titled("Service Account", "Service Accounts", "name", "id")
    .columns("id", "name", "scopesText", "status", "expiresAt", "lastUsedAt")
    .filters("status")
    .scopes(readScope, configureScope);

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
      .property("maxFlows", Edm.int32, "Max. Flows")
      .property("maxMessagesPerDay", Edm.int32, "Max. Messages / Day")
      .property("maxApiProxies", Edm.int32, "Max. API Proxies")
      .property("flowQuota", Edm.int32, "Flow Quota")
      .property("messageQuota", Edm.int32, "Message Quota")
      .property("apiProxyQuota", Edm.int32, "API Proxy Quota")
      .property("flows", Edm.int32, "Flows")
      .property("messages", Edm.int32, "Messages (24 h)")
      .property("apiProxies", Edm.int32, "API Proxies")
      .property("users", Edm.int32, "Users")
      .computed("flowQuota", "messageQuota", "apiProxyQuota", "flows", "messages", "apiProxies", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "flows", "messages", "users", "adminUser")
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("PublishResult").property("topic", Edm.string_, "Topic")
    .property("subscriptions", Edm.int32, "Subscriptions").property("enqueued", Edm.int32, "Enqueued")
    .property("deadLettered", Edm.int32, "Dead Lettered").property("discarded", Edm.int32, "Discarded")
    .property("queues", Edm.string_, "Queues");

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("DeployFlow", "IntegrationFlow").parameter("id", Edm.string_, false).labelled("Deploy")
    .requires(operateScope);
  m.action("UndeployFlow", "IntegrationFlow").parameter("id", Edm.string_, false).labelled("Undeploy")
    .requires(operateScope);
  m.action("SendMessage", "MessageLog").parameter("flowId", Edm.string_, false).parameter("payload")
    .parameter("sender").parameter("correlationId").parameter("channel").labelled("Send Test Message")
    .requires(operateScope);
  m.action("RetryMessage", "MessageLog").parameter("id", Edm.string_, false).labelled("Retry").requires(operateScope);
  m.action("CancelMessage", "MessageLog").parameter("id", Edm.string_, false).labelled("Cancel")
    .requires(operateScope);
  m.action("PublishEvent", "PublishResult").parameter("topic", Edm.string_, false).parameter("payload")
    .labelled("Publish Event").requires(operateScope);
  m.action("PurgeQueue", "MessageQueue").parameter("id", Edm.string_, false).labelled("Purge").requires(operateScope);
  m.action("TestWebhook", "Webhook").parameter("id", Edm.string_, false).labelled("Test").requires(configureScope);
  m.action("RotateSecret", "ServiceAccount").parameter("id", Edm.string_, false).labelled("New Secret")
    .requires(configureScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["packages", "flows", "mappings", "apiProxies", "apiProducts", "queues",
  "subscriptions", "partners", "messages", "webhooks", "accounts"];
enum string[] housekeepingResultNames = ["logEntries", "purgedMessages", "expiredEvents"];
/// "runningJobs" → "Running Jobs", "logEntriesLast24h" → "Log Entries (24 h)",
/// "ratePercent" → "Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Kb": " (KB)", "Mb": " (MB)", "Ms": " (ms)", "Percent": " (%)"])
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
  import std.traits : FieldNameTuple;

  auto m = integrationSuiteModel();
  m.validate();
  assert(m.has("IntegrationFlows") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("IntegrationFlows").propertyOf("runtimeStatus").computed && !m.find("IntegrationFlows").propertyOf("version").computed);
  assert(m.find("ServiceAccounts").propertyOf("secret").computed);
  assert(m.findAction("SendMessage").returnEdmType == "uim.integrationsuite.MessageLog");
  assert(statisticLabel("messagesLast24h") == "Messages (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
