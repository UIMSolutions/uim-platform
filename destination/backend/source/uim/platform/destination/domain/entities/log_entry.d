/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "destination.created"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords or tokens.
module uim.platform.destination.domain.entities.log_entry;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct LogEntry {
  mixin TenantEntity!LogEntryId;

  LogCategory category = LogCategory.system;
  LogSeverity severity = LogSeverity.info;
  string eventType;
  string subject;
  string message;
  string details; /// JSON object as text

  void validate() const {
    requireText(eventType, "eventType");
    requireMaxLength(eventType, 100, "eventType");
    requireMaxLength(subject, 256, "subject");
    requireMaxLength(message, 2000, "message");
    requireMaxLength(details, 8000, "details");
  }
}

/// Category of an event type by its prefix ("login.failed" → security;
/// jobs, deployments and generations are operations).
LogCategory categoryOf(string eventType) pure {
  auto dot = eventType.indexOf('.');
  auto prefix = dot > 0 ? eventType[0 .. dot] : eventType;
  switch (prefix) {
  case "login":
  case "password":
  case "token":
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
  case "tenant":
    return LogCategory.administration;
  case "destination":
  case "fragment":
  case "certificate":
    return LogCategory.configuration;
  case "lookup":
  case "check":
  case "import":
  case "export":
    return LogCategory.operation;
  default:
    return LogCategory.system;
  }
}

/// Severity of an event type by its outcome ("….failed" → warning).
LogSeverity severityOf(string eventType) pure {
  if (eventType.endsWith(".error"))
    return LogSeverity.error;
  if (eventType.endsWith(".failed") || eventType.endsWith(".locked") || eventType.endsWith(".deleted")
    || eventType.endsWith(".purged") || eventType.endsWith(".suspended") || eventType.endsWith(".offboarded")
    || eventType.endsWith(".expired"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("destination.created") == LogCategory.configuration && severityOf("destination.created") == LogSeverity.info);
  assert(categoryOf("lookup.succeeded") == LogCategory.operation && categoryOf("certificate.updated") == LogCategory.configuration);
  assert(categoryOf("check.failed") == LogCategory.operation && severityOf("check.failed") == LogSeverity.warning);
  assert(severityOf("destination.deleted") == LogSeverity.warning && severityOf("x.error") == LogSeverity.error);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("tenant.onboarded") == LogCategory.administration);
  assert(categoryOf("seed") == LogCategory.system && categoryOf("import.completed") == LogCategory.operation);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(DstErrorKind.invalid, () { e.validate(); }));
}
