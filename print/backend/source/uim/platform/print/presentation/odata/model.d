/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): the use cases check in addition the
/// owner of tasks and documents (Print: own, Operate / Manage: all).
/// Timestamps are Edm.DateTimeOffset; list valued attributes are collections
/// of strings with a computed "…Text" companion for tables. The document
/// content (Base64) and user passwords are write-only.
module uim.platform.print.presentation.odata.model;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.print";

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

ODataServiceModel printModel() {
  auto m = new ODataServiceModel(odataNamespace, "PrintService", "Print Service");

  // ── printing ────────────────────────────────────────────────────────────
  audited(m.entitySet("Queues", "Queue")
      .property("id", Edm.string_, "Queue", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("printerId", Edm.string_, "Printer")
      .property("printerName", Edm.string_, "Printer Name")
      .property("location", Edm.string_, "Location")
      .property("costCenter", Edm.string_, "Cost Center")
      .property("paperFormat", Edm.string_, "Paper Format")
      .property("isDefault", Edm.boolean, "Default")
      .property("maxRetries", Edm.int32, "Max. Retries")
      .property("retentionDays", Edm.int32, "Retention (Days)")
      .property("dispatching", Edm.boolean, "Dispatching")
      .property("pendingTaskCount", Edm.int32, "Pending")
      .property("openTaskCount", Edm.int32, "Open")
      .property("taskCount", Edm.int32, "Tasks")
      .computed("printerName", "dispatching", "pendingTaskCount", "openTaskCount", "taskCount"))
    .writable()
    .titled("Queue", "Queues", "name", "id")
    .columns("name", "id", "status", "printerName", "isDefault", "pendingTaskCount", "location")
    .filters("status", "printerId", "isDefault", "location")
    .scopes(readScope, manageScope);

  audited(listed(listed(m.entitySet("Printers", "Printer")
      .property("id", Edm.string_, "Printer", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("protocol", Edm.string_, "Protocol")
      .property("host", Edm.string_, "Host")
      .property("port", Edm.int32, "Port")
      .property("queueName", Edm.string_, "Device Queue")
      .property("uri", Edm.string_, "Device URI")
      .property("location", Edm.string_, "Location")
      .property("model", Edm.string_, "Model")
      .property("vendor", Edm.string_, "Vendor"), "supportedFormats", "Formats"), "supportedPaperFormats",
      "Paper Formats")
      .property("colorCapable", Edm.boolean, "Color")
      .property("duplexCapable", Edm.boolean, "Duplex")
      .property("clientId", Edm.string_, "Print Client")
      .property("clientName", Edm.string_, "Print Client Name")
      .property("statusChangedAt", Edm.dateTimeOffset, "Status Since")
      .property("queueCount", Edm.int32, "Queues")
      .computed("uri", "clientName", "statusChangedAt", "queueCount"))
    .writable()
    .titled("Printer", "Printers", "name", "id")
    .columns("name", "status", "protocol", "host", "location", "clientName", "queueCount")
    .filters("status", "protocol", "clientId", "colorCapable", "duplexCapable", "location")
    .scopes(readScope, manageScope);

  audited(m.entitySet("Documents", "Document")
      .property("id", Edm.string_, "Document", false)
      .property("fileName", Edm.string_, "File Name", false)
      .property("mimeType", Edm.string_, "MIME Type")
      .property("format", Edm.string_, "Format")
      .property("description", Edm.string_, "Description")
      .property("content", Edm.string_, "Content (Base64)")
      .property("storageUri", Edm.string_, "Storage URI")
      .property("sizeBytes", Edm.int64, "Size (Bytes)")
      .property("checksum", Edm.string_, "Checksum")
      .property("expiresAt", Edm.string_, "Expires At")
      .property("expired", Edm.boolean, "Expired")
      .property("hasContent", Edm.boolean, "Content Stored")
      .property("openTaskCount", Edm.int32, "Open Tasks")
      .property("taskCount", Edm.int32, "Tasks")
      .computed("sizeBytes", "checksum", "expired", "hasContent", "openTaskCount", "taskCount")
      .immutableProps("fileName", "mimeType", "format", "content", "storageUri"))
    .writable()
    .titled("Document", "Documents", "fileName", "description")
    .columns("fileName", "format", "sizeBytes", "description", "createdBy", "expiresAt", "openTaskCount")
    .filters("format", "mimeType", "expired", "createdBy")
    .scopes(readScope, printScope);

  audited(m.entitySet("Clients", "Client")
      .property("id", Edm.string_, "Print Client", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("clientVersion", Edm.string_, "Version")
      .property("hostName", Edm.string_, "Host Name")
      .property("ipAddress", Edm.string_, "IP Address")
      .property("osType", Edm.string_, "Operating System")
      .property("osVersion", Edm.string_, "OS Version")
      .property("lastSeenAt", Edm.dateTimeOffset, "Last Seen")
      .property("online", Edm.boolean, "Online")
      .property("hasToken", Edm.boolean, "Token Issued")
      .property("tokenIssuedAt", Edm.dateTimeOffset, "Token Issued At")
      .property("printerCount", Edm.int32, "Printers")
      .computed("status", "lastSeenAt", "online", "hasToken", "tokenIssuedAt", "printerCount"))
    .writable()
    .titled("Print Client", "Print Clients", "name", "id")
    .columns("name", "status", "hostName", "clientVersion", "lastSeenAt", "printerCount")
    .filters("status", "osType", "hasToken")
    .scopes(readScope, manageScope);

  audited(m.entitySet("Tasks", "Task")
      .property("id", Edm.string_, "Print Task", false)
      .property("jobName", Edm.string_, "Job Name")
      .property("queueId", Edm.string_, "Queue")
      .property("queueName", Edm.string_, "Queue Name")
      .property("documentId", Edm.string_, "Document", false)
      .property("documentName", Edm.string_, "Document Name")
      .property("format", Edm.string_, "Format")
      .property("senderApplication", Edm.string_, "Sending Application")
      .property("status", Edm.string_, "Status")
      .property("copies", Edm.int32, "Copies")
      .property("paperFormat", Edm.string_, "Paper Format")
      .property("colorPrint", Edm.boolean, "Color")
      .property("duplexPrint", Edm.boolean, "Duplex")
      .property("tray", Edm.string_, "Tray")
      .property("priority", Edm.int32, "Priority")
      .property("errorMessage", Edm.string_, "Error")
      .property("retryCount", Edm.int32, "Retries")
      .property("clientId", Edm.string_, "Print Client")
      .property("printerId", Edm.string_, "Printer")
      .property("printerName", Edm.string_, "Printer Name")
      .property("fetchedAt", Edm.dateTimeOffset, "Fetched At")
      .property("finishedAt", Edm.dateTimeOffset, "Finished At")
      .property("editable", Edm.boolean, "Editable")
      .property("canRetry", Edm.boolean, "Can Retry")
      .computed("queueName", "documentName", "format", "status", "errorMessage", "retryCount", "clientId", "printerId",
        "printerName", "fetchedAt", "finishedAt", "editable", "canRetry")
      .immutableProps("queueId", "documentId"))
    .writable()
    .titled("Print Task", "Print Tasks", "jobName", "status")
    .columns("jobName", "queueName", "status", "copies", "priority", "createdBy", "createdAt")
    .filters("status", "queueId", "documentId", "clientId", "createdBy", "senderApplication")
    .scopes(readScope, printScope);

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
    stats.property(name, name == "documentBytes" ? Edm.int64 : Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("ClientTokenResult")
    .property("clientId", Edm.string_, "Print Client")
    .property("token", Edm.string_, "Token");
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SubmitPrintJob", "Task")
    .parameter("fileName", Edm.string_, false).parameter("mimeType", Edm.string_).parameter("format", Edm.string_)
    .parameter("content", Edm.string_).parameter("storageUri", Edm.string_).parameter("description", Edm.string_)
    .parameter("expiresAt", Edm.string_).parameter("queueId", Edm.string_).parameter("jobName", Edm.string_)
    .parameter("senderApplication", Edm.string_).parameter("copies", Edm.int32).parameter("paperFormat", Edm.string_)
    .parameter("colorPrint", Edm.boolean).parameter("duplexPrint", Edm.boolean).parameter("tray", Edm.string_)
    .parameter("priority", Edm.int32).labelled("Print").requires(printScope);
  m.action("CancelTask", "Task").parameter("id", Edm.string_, false).labelled("Cancel").requires(printScope);
  m.action("RetryTask", "Task").parameter("id", Edm.string_, false).labelled("Retry").requires(printScope);
  m.action("SetTaskStatus", "Task").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .parameter("errorMessage", Edm.string_).labelled("Set Status").requires(operateScope);
  m.action("SetQueueStatus", "Queue").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Pause / Resume").requires(operateScope);
  m.action("SetPrinterStatus", "Printer").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Set Printer Status").requires(operateScope);
  m.action("IssueClientToken", "ClientTokenResult").parameter("id", Edm.string_, false).labelled("Issue Token")
    .requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Clean Up").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = ["queues", "printers", "clients", "documents", "tasks"];
enum string[] housekeepingResultNames = ["logEntries", "tasks", "documents", "clients"];

/// "pendingTasks" → "Pending Tasks", "printedLast24h" → "Printed (24 h)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  if (name.endsWith("Last24h")) {
    name = name[0 .. $ - "Last24h".length];
    suffix = " (24 h)";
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

  auto m = printModel();
  m.validate();
  assert(m.has("Tasks") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(!m.find("LogEntries").insertable && m.find("Tasks").propertyOf("queueId").immutable_);
  assert(m.find("Tasks").propertyOf("status").computed && m.find("Documents").propertyOf("content").immutable_);
  assert(m.findAction("CancelTask").returnEdmType == "uim.print.Task");
  assert(statisticLabel("printedLast24h") == "Printed (24 h)" && statisticLabel("pendingTasks") == "Pending Tasks");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
