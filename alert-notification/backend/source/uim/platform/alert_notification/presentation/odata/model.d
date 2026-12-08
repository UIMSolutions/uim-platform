/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): conditions, actions and subscriptions
/// Read / Configure; events Read / Produce (they cannot be changed; deleting
/// needs Configure); deliveries Read (read only); users, roles and the audit
/// log Admin. Enabling, disabling, snoozing, tests, retries and the routing
/// preview are actions. Statuses, counters and the names of referenced
/// objects are computed. Times are Edm.DateTimeOffset; tags are "key=value"
/// texts. User passwords are write-only.
module uim.platform.alert_notification.presentation.odata.model;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.alertnotification";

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

ODataServiceModel alertNotificationModel() {
  auto m = new ODataServiceModel(odataNamespace, "AlertNotificationService", "Alert Notification");
  // ── routing configuration ───────────────────────────────────────────────
  audited(listed(m.entitySet("Conditions", "Condition")
      .property("id", Edm.string_, "Condition", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("propertyKey", Edm.string_, "Property", false)
      .property("tagKey", Edm.string_, "Tag")
      .property("predicate", Edm.string_, "Predicate", false)
      .property("propertyValue", Edm.string_, "Value")
      .property("mandatory", Edm.boolean, "Mandatory")
      .property("expression", Edm.string_, "Expression"), "labels", "Labels")
      .property("subscriptionCount", Edm.int32, "Subscriptions")
      .computed("expression", "subscriptionCount"))
    .writable()
    .titled("Condition", "Conditions", "name", "expression")
    .columns("name", "expression", "mandatory", "subscriptionCount")
    .filters("propertyKey", "predicate", "mandatory")
    .scopes(readScope, configureScope);
  audited(listed(m.entitySet("Actions", "Action")
      .property("id", Edm.string_, "Action", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("type", Edm.string_, "Type", false)
      .property("state", Edm.string_, "State")
      .property("destination", Edm.string_, "Destination")
      .property("fallbackActionId", Edm.string_, "Fallback Action")
      .property("fallbackActionName", Edm.string_, "Fallback"), "labels", "Labels")
      .property("deliveredCount", Edm.int32, "Delivered")
      .property("failedCount", Edm.int32, "Failed")
      .property("lastDeliveredAt", Edm.dateTimeOffset, "Last Delivery")
      .property("lastFailedAt", Edm.dateTimeOffset, "Last Failure")
      .property("subscriptionCount", Edm.int32, "Subscriptions")
      .computed("fallbackActionName", "deliveredCount", "failedCount", "lastDeliveredAt", "lastFailedAt",
        "subscriptionCount"))
    .writable()
    .titled("Action", "Actions", "name", "type")
    .columns("name", "type", "state", "destination", "fallbackActionName", "deliveredCount", "failedCount")
    .filters("type", "state")
    .scopes(readScope, configureScope);
  audited(listed(listed(listed(m.entitySet("Subscriptions", "Subscription")
      .property("id", Edm.string_, "Subscription", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description"), "conditionIds", "Conditions"), "actionIds", "Actions")
      .property("state", Edm.string_, "State")
      .property("active", Edm.boolean, "Active")
      .property("snoozedUntil", Edm.dateTimeOffset, "Snoozed Until"), "labels", "Labels")
      .property("matchedCount", Edm.int32, "Matched Events")
      .property("lastMatchedAt", Edm.dateTimeOffset, "Last Match")
      .computed("active", "snoozedUntil", "matchedCount", "lastMatchedAt"))
    .writable()
    .titled("Subscription", "Subscriptions", "name", "description")
    .columns("name", "state", "active", "conditionIdsText", "actionIdsText", "snoozedUntil", "matchedCount")
    .filters("state", "active")
    .scopes(readScope, configureScope);
  // ── events and deliveries ───────────────────────────────────────────────
  audited(listed(m.entitySet("Events", "Event")
      .property("id", Edm.string_, "Event", false)
      .property("eventType", Edm.string_, "Event Type", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("subject", Edm.string_, "Subject", false)
      .property("body", Edm.string_, "Body")
      .property("region", Edm.string_, "Region")
      .property("resourceName", Edm.string_, "Resource")
      .property("resourceType", Edm.string_, "Resource Type")
      .property("resourceInstance", Edm.string_, "Resource Instance"), "tags", "Tags")
      .property("eventTimestamp", Edm.dateTimeOffset, "Event Time")
      .property("status", Edm.string_, "Status")
      .property("subscriptionsText", Edm.string_, "Subscriptions")
      .property("deliveryCount", Edm.int32, "Deliveries")
      .property("deliveredCount", Edm.int32, "Delivered")
      .property("pendingCount", Edm.int32, "Pending")
      .property("failedCount", Edm.int32, "Failed")
      .computed("status", "subscriptionsText", "deliveryCount", "deliveredCount", "pendingCount", "failedCount"))
    .writable(true, false, true)
    .titled("Event", "Events", "subject", "eventType")
    .columns("createdAt", "severity", "eventType", "subject", "resourceName", "region", "status", "deliveryCount")
    .filters("severity", "category", "eventType", "status", "region", "resourceName")
    .scopes(readScope, produceScope);
  audited(m.entitySet("Deliveries", "Delivery")
      .property("id", Edm.string_, "Delivery", false)
      .property("eventId", Edm.string_, "Event")
      .property("eventType", Edm.string_, "Event Type")
      .property("severity", Edm.string_, "Severity")
      .property("subject", Edm.string_, "Subject")
      .property("subscriptionId", Edm.string_, "Subscription")
      .property("subscriptionName", Edm.string_, "Subscription Name")
      .property("actionId", Edm.string_, "Action")
      .property("actionName", Edm.string_, "Action Name")
      .property("actionType", Edm.string_, "Channel")
      .property("status", Edm.string_, "Status")
      .property("stored", Edm.boolean, "Stored Event")
      .property("attempts", Edm.int32, "Attempts")
      .property("lastAttemptAt", Edm.dateTimeOffset, "Last Attempt")
      .property("nextAttemptAt", Edm.dateTimeOffset, "Next Attempt")
      .property("deliveredAt", Edm.dateTimeOffset, "Delivered At")
      .property("message", Edm.string_, "Message")
      .property("viaFallback", Edm.boolean, "Fallback")
      .property("test", Edm.boolean, "Test"))
    .writable(false, false, false)
    .titled("Delivery", "Deliveries", "subject", "actionName")
    .columns("createdAt", "subject", "actionName", "actionType", "status", "attempts", "message")
    .filters("status", "actionType", "actionId", "eventId", "subscriptionId", "stored", "test")
    .scopes(readScope, operateScope);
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
  m.complexType("RoutingPreview")
    .property("subscriptionIds", Edm.string_, "Subscription IDs")
    .property("actionIds", Edm.string_, "Action IDs")
    .property("subscriptionsText", Edm.string_, "Subscriptions")
    .property("actionsText", Edm.string_, "Actions");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SetActionState", "Action").parameter("id", Edm.string_, false).parameter("state", Edm.string_, false)
    .labelled("Enable / Disable").requires(operateScope);
  m.action("TestAction", "Delivery").parameter("id", Edm.string_, false).labelled("Send Test")
    .requires(operateScope);
  m.action("SetSubscriptionState", "Subscription").parameter("id", Edm.string_, false)
    .parameter("state", Edm.string_, false).labelled("Enable / Disable").requires(operateScope);
  m.action("SnoozeSubscription", "Subscription").parameter("id", Edm.string_, false)
    .parameter("minutes", Edm.int32, false).labelled("Snooze").requires(operateScope);
  m.action("RetryDelivery", "Delivery").parameter("id", Edm.string_, false).labelled("Retry").requires(operateScope);
  auto preview = m.action("PreviewRouting", "RoutingPreview").parameter("eventType", Edm.string_, false)
    .parameter("category").parameter("severity").parameter("subject", Edm.string_, false).parameter("region")
    .parameter("resourceName").parameter("resourceType").parameter("resourceInstance").parameter("tags")
    .labelled("Preview Routing").requires(readScope);
  preview.parameters[$ - 1].collection = true; // tags: Collection(Edm.String), like the property of Events
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = ["conditions", "actions", "subscriptions", "events", "deliveries"];
enum string[] housekeepingResultNames = [
    "logEntries", "retriedDeliveries", "recoveredDeliveries", "failedDeliveries", "fallbackDeliveries",
    "endedSnoozes", "expiredEvents"
  ];

/// "activeSubscriptions" → "Active Subscriptions", "logEntriesLast24h" → "Log Entries (24 h)",
/// "deliveryRatePercent" → "Delivery Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Kb": " (KB)", "Mb": " (MB)", "Percent": " (%)"])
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

  auto m = alertNotificationModel();
  m.validate();
  assert(m.has("Subscriptions") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Events").propertyOf("status").computed && m.find("Subscriptions").propertyOf("active").computed);
  assert(m.findAction("RetryDelivery").returnEdmType == "uim.alertnotification.Delivery");
  assert(m.findAction("PreviewRouting").parameters[$ - 1].edmType == "Collection(Edm.String)", "tags are a list");
  assert(statisticLabel("logEntriesLast24h") == "Log Entries (24 h)");
  assert(statisticLabel("deliveryRatePercent") == "Delivery Rate (%)");
  assert(statisticLabel("activeSubscriptions") == "Active Subscriptions");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
