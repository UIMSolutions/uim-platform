/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "customer.registered"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords or tokens.
module uim.platform.customer_identity.domain.entities.log_entry;

import uim.platform.customer_identity;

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
/// customers, consents, sessions and identities are operations).
LogCategory categoryOf(string eventType) pure {
  auto dot = eventType.indexOf('.');
  auto prefix = dot > 0 ? eventType[0 .. dot] : eventType;
  switch (prefix) {
  case "login":
  case "password":
  case "token":
  case "secret":
  case "customerLogin":
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
  case "tenant":
  case "subscription":
    return LogCategory.administration;
  case "provider":
  case "screenset":
  case "policy":
  case "statement":
  case "account":
    return LogCategory.configuration;
  case "customer":
  case "consent":
  case "session":
  case "identity":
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
    || eventType.endsWith(".purged") || eventType.endsWith(".erased") || eventType.endsWith(".revoked")
    || eventType.endsWith(".withdrawn") || eventType.endsWith(".suspended") || eventType.endsWith(".offboarded")
    || eventType.endsWith(".refused"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("provider.created") == LogCategory.configuration && severityOf("provider.created") == LogSeverity.info);
  assert(categoryOf("customer.registered") == LogCategory.operation && categoryOf("policy.updated") == LogCategory.configuration);
  assert(categoryOf("customerLogin.failed") == LogCategory.security && severityOf("customer.erased") == LogSeverity.warning);
  assert(categoryOf("consent.withdrawn") == LogCategory.operation && severityOf("consent.withdrawn") == LogSeverity.warning);
  assert(categoryOf("secret.generated") == LogCategory.security && categoryOf("session.revoked") == LogCategory.operation);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("tenant.onboarded") == LogCategory.administration);
  assert(categoryOf("seed") == LogCategory.system && severityOf("x.error") == LogSeverity.error);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(CidErrorKind.invalid, () { e.validate(); }));
}
