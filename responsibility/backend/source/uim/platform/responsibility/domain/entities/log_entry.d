/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "run.started"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords, tokens or notebook sources.
module uim.platform.responsibility.domain.entities.log_entry;

import uim.platform.responsibility;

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
  auto action = dot > 0 ? eventType[dot + 1 .. $] : "";
  switch (prefix) {
  case "login":
  case "password":
  case "token":
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
    return LogCategory.administration;
  case "workspace":
    return LogCategory.configuration;
  case "cluster":
  case "warehouse":
    // starting and stopping compute is operations, maintaining it configuration
    return ["created", "updated", "deleted"].canFind(action) ? LogCategory.configuration : LogCategory.operations;
  case "notebook":
  case "job":
  case "experiment":
  case "model":
    return LogCategory.development;
  case "run":
    return LogCategory.operations;
  case "table":
  case "dataProduct":
    return LogCategory.data;
  default:
    return LogCategory.system;
  }
}

/// Severity of an event type by its outcome ("….failed" → warning).
LogSeverity severityOf(string eventType) pure {
  if (eventType.endsWith(".error"))
    return LogSeverity.error;
  if (eventType.endsWith(".failed") || eventType.endsWith(".locked") || eventType.endsWith(".deleted")
    || eventType.endsWith(".cancelled") || eventType.endsWith(".purged") || eventType.endsWith(".timedOut")
    || eventType.endsWith(".terminated") || eventType.endsWith(".stopped") || eventType.endsWith(".autoTerminated"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("run.started") == LogCategory.operations && severityOf("run.started") == LogSeverity.info);
  assert(categoryOf("cluster.created") == LogCategory.configuration && categoryOf("cluster.started") == LogCategory.operations);
  assert(categoryOf("table.created") == LogCategory.data && categoryOf("dataProduct.synced") == LogCategory.data);
  assert(categoryOf("model.stageChanged") == LogCategory.development && categoryOf("user.created") == LogCategory.administration);
  assert(categoryOf("seed") == LogCategory.system && severityOf("run.failed") == LogSeverity.warning);
  assert(severityOf("cluster.autoTerminated") == LogSeverity.warning);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(RspErrorKind.invalid, () { e.validate(); }));
}
