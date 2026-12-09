/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "execution.succeeded"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords or tokens.
module uim.platform.automation_pilot.domain.entities.log_entry;

import uim.platform.automation_pilot;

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
/// executions, events and backups are operations).
LogCategory categoryOf(string eventType) pure {
  auto dot = eventType.indexOf('.');
  auto prefix = dot > 0 ? eventType[0 .. dot] : eventType;
  switch (prefix) {
  case "login":
  case "password":
  case "token":
  case "secret":
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
  case "tenant":
  case "subscription":
    return LogCategory.administration;
  case "catalog":
  case "command":
  case "inputset":
  case "schedule":
  case "trigger":
  case "account":
  case "connector":
    return LogCategory.configuration;
  case "execution":
  case "event":
  case "backup":
  case "content":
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
    || eventType.endsWith(".purged") || eventType.endsWith(".rejected") || eventType.endsWith(".rolledBack")
    || eventType.endsWith(".timedOut") || eventType.endsWith(".suspended") || eventType.endsWith(".offboarded")
    || eventType.endsWith(".cancelled"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("command.created") == LogCategory.configuration && severityOf("command.created") == LogSeverity.info);
  assert(categoryOf("execution.succeeded") == LogCategory.operation && categoryOf("schedule.updated") == LogCategory.configuration);
  assert(categoryOf("execution.approved") == LogCategory.operation && severityOf("execution.rejected") == LogSeverity.warning);
  assert(severityOf("execution.timedOut") == LogSeverity.warning && severityOf("x.error") == LogSeverity.error);
  assert(categoryOf("secret.generated") == LogCategory.security && categoryOf("backup.restored") == LogCategory.operation);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("tenant.onboarded") == LogCategory.administration);
  assert(categoryOf("seed") == LogCategory.system);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(AplErrorKind.invalid, () { e.validate(); }));
}
