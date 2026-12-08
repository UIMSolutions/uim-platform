/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the audit log: what happened (event type, e.g.
/// "freightOrder.created"), to which resource (subject), by whom (createdBy) and
/// when (createdAt). Entries carry ids, states and changed field names —
/// never passwords or tokens.
module uim.platform.logistic_management.domain.entities.log_entry;

import uim.platform.logistic_management;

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
    return LogCategory.security;
  case "user":
  case "role":
  case "log":
    return LogCategory.administration;
  case "carrier":
  case "location":
    return LogCategory.masterData;
  case "freightOrder":
  case "shipment":
    return LogCategory.transportation;
  case "delivery":
  case "deliveryItem":
    return LogCategory.delivery;
  case "warehouseOrder":
  case "warehouseTask":
    return LogCategory.warehouse;
  default:
    return LogCategory.system;
  }
}

/// Severity of an event type by its outcome ("….failed" → warning).
LogSeverity severityOf(string eventType) pure {
  if (eventType.endsWith(".error"))
    return LogSeverity.error;
  if (eventType.endsWith(".failed") || eventType.endsWith(".locked") || eventType.endsWith(".deleted")
    || eventType.endsWith(".purged") || eventType.endsWith(".cancelled") || eventType.endsWith(".difference"))
    return LogSeverity.warning;
  return LogSeverity.info;
}

///
unittest {
  assert(categoryOf("login.failed") == LogCategory.security && severityOf("login.failed") == LogSeverity.warning);
  assert(categoryOf("carrier.created") == LogCategory.masterData && severityOf("carrier.created") == LogSeverity.info);
  assert(categoryOf("freightOrder.cancelled") == LogCategory.transportation);
  assert(severityOf("freightOrder.cancelled") == LogSeverity.warning);
  assert(categoryOf("deliveryItem.deleted") == LogCategory.delivery && severityOf("deliveryItem.deleted") == LogSeverity.warning);
  assert(categoryOf("warehouseTask.confirmed") == LogCategory.warehouse);
  assert(severityOf("warehouseTask.difference") == LogSeverity.warning && severityOf("x.error") == LogSeverity.error);
  assert(categoryOf("user.created") == LogCategory.administration && categoryOf("seed") == LogCategory.system);
  LogEntry e;
  e.id = LogEntryId("x");
  assert(failsWith(LgmErrorKind.invalid, () { e.validate(); }));
}
