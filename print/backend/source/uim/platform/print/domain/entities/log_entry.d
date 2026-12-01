/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "task.submitted"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords, client tokens or document contents.
module uim.platform.print.domain.entities.log_entry;

import uim.platform.print;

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

/// Category of an event type by its prefix ("login.failed" → security).
LogCategory categoryOf(string eventType) pure {
  auto dot = eventType.indexOf('.');
  auto prefix = dot > 0 ? eventType[0 .. dot] : eventType;
  switch (prefix) {
  case "login":
  case "password":
  case "token":
  case "clientToken":
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
    return LogCategory.administration;
  case "queue":
  case "printer":
  case "client":
    return LogCategory.configuration;
  case "task":
  case "document":
    return LogCategory.printing;
  case "agent":
    return LogCategory.client;
  default:
    return LogCategory.system;
  }
}

/// Severity of an event type by its outcome ("….failed" → warning).
LogSeverity severityOf(string eventType) pure {
  if (eventType.endsWith(".error"))
    return LogSeverity.error;
  if (eventType.endsWith(".failed") || eventType.endsWith(".locked") || eventType.endsWith(".deleted")
    || eventType.endsWith(".cancelled") || eventType.endsWith(".purged") || eventType.endsWith(".rejected")
    || eventType.endsWith(".paused") || eventType.endsWith(".silent"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("task.submitted") == LogCategory.printing && severityOf("task.submitted") == LogSeverity.info);
  assert(categoryOf("queue.paused") == LogCategory.configuration && severityOf("queue.paused") == LogSeverity.warning);
  assert(categoryOf("agent.fetched") == LogCategory.client && categoryOf("clientToken.issued") == LogCategory.security);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("seed") == LogCategory.system);
  assert(severityOf("task.failed") == LogSeverity.warning);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(PrtErrorKind.invalid, () { e.validate(); }));
}
