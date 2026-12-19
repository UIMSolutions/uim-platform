/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "flow.deployed"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords or tokens.
module uim.platform.integration_suite.domain.entities.log_entry;

import uim.platform.integration_suite;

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

/// Event types of the integration runtime (operations).
enum string[] operationEvents = [
  "flow.deployed", "flow.undeployed", "flow.deploymentFailed", "queue.purged", "queue.full"
];

/// Category of an event type by its prefix ("login.failed" → security;
/// deployments, messages and events are operations).
LogCategory categoryOf(string eventType) pure {
  if (operationEvents.canFind(eventType))
    return LogCategory.operation;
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
  case "package":
  case "flow":
  case "mapping":
  case "api":
  case "product":
  case "queue":
  case "topic":
  case "partner":
  case "webhook":
  case "account":
    return LogCategory.configuration;
  case "message":
  case "event":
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
    || eventType.endsWith(".purged") || eventType.endsWith(".rejected") || eventType.endsWith(".suspended")
    || eventType.endsWith(".offboarded") || eventType.endsWith(".cancelled") || eventType.endsWith(".undeployed")
    || eventType.endsWith(".expired") || eventType.endsWith(".full") || eventType.endsWith(".retired"))
    return LogSeverity.warning;
  if (eventType.endsWith(".deploymentFailed"))
    return LogSeverity.error;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("flow.created") == LogCategory.configuration && severityOf("flow.created") == LogSeverity.info);
  assert(categoryOf("flow.deployed") == LogCategory.operation && severityOf("flow.deploymentFailed") == LogSeverity.error);
  assert(categoryOf("message.failed") == LogCategory.operation && severityOf("message.cancelled") == LogSeverity.warning);
  assert(categoryOf("queue.purged") == LogCategory.operation && categoryOf("log.purged") == LogCategory.administration);
  assert(categoryOf("secret.generated") == LogCategory.security && categoryOf("partner.created") == LogCategory.configuration);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("tenant.onboarded") == LogCategory.administration);
  assert(categoryOf("seed") == LogCategory.system && severityOf("x.error") == LogSeverity.error);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(IsuErrorKind.invalid, () { e.validate(); }));
}
