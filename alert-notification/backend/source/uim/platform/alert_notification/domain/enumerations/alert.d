/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "NOT_EQUALS", "not-equals" and "notEquals" name the same predicate).
module uim.platform.alert_notification.domain.enumerations.alert;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Category of an alert event.
enum EventCategory : string {
  notification = "notification", /// information, no action needed
  alert = "alert", /// something unusual that needs attention
  exception_ = "exception" /// an error that needs immediate action
}

/// Severity of an alert event, in ascending order (see severityRank).
enum EventSeverity : string {
  info = "info",
  notice = "notice",
  warning = "warning",
  error = "error",
  fatal = "fatal"
}

/// Outcome of the routing of an event (derived from its deliveries):
///   unmatched    no enabled subscription matched
///   delivered    every delivery succeeded
///   pending      at least one delivery waits for a retry
///   partial      some deliveries failed for good, others succeeded
///   undelivered  every delivery failed for good
enum EventStatus : string {
  unmatched = "unmatched",
  delivered = "delivered",
  pending = "pending",
  partial = "partial",
  undelivered = "undelivered"
}

/// The event property a condition looks at ("tag": the tag named by tagKey).
enum PropertyKey : string {
  eventType = "eventType",
  category = "category",
  severity = "severity",
  subject = "subject",
  body = "body",
  region = "region",
  resourceName = "resourceName",
  resourceType = "resourceType",
  resourceInstance = "resourceInstance",
  tag = "tag"
}

/// Comparison of a condition (text comparisons ignore case; lessThan and
/// greaterThan compare numbers, severities by rank, other texts lexically).
enum Predicate : string {
  equals = "equals",
  notEquals = "notEquals",
  contains = "contains",
  notContains = "notContains",
  startsWith = "startsWith",
  endsWith = "endsWith",
  lessThan = "lessThan",
  greaterThan = "greaterThan",
  exists = "exists", /// the property has a value (the tag is present)
  notExists = "notExists"
}

/// Delivery channel of an action.
enum ActionType : string {
  store = "store", /// keep the event for the consumer (pull) API
  email = "email",
  webhook = "webhook",
  slack = "slack",
  msTeams = "msTeams",
  serviceNow = "serviceNow",
  pagerDuty = "pagerDuty",
  jira = "jira"
}

/// Operational state of an action or a subscription.
enum ResourceState : string {
  enabled = "enabled",
  disabled = "disabled"
}

/// pending → delivered | pending (retry) | failed;  failed → pending (manual retry).
enum DeliveryStatus : string {
  pending = "pending",
  delivered = "delivered",
  failed = "failed"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  configuration = "configuration", /// conditions, actions, subscriptions
  routing = "routing", /// events and their deliveries
  system = "system" /// start, demo content, housekeeping
}

/// Rank of a severity (info 0 … fatal 4).
int severityRank(EventSeverity s) pure {
  final switch (s) {
  case EventSeverity.info:
    return 0;
  case EventSeverity.notice:
    return 1;
  case EventSeverity.warning:
    return 2;
  case EventSeverity.error:
    return 3;
  case EventSeverity.fatal:
    return 4;
  }
}

/// Error and fatal events count as critical (KPIs).
bool isCritical(EventSeverity s) pure {
  return severityRank(s) >= severityRank(EventSeverity.error);
}

/// Predicates that need no comparison value.
bool needsValue(Predicate p) pure {
  return p != Predicate.exists && p != Predicate.notExists;
}

/// Actions that send to an http(s) endpoint.
bool usesUrl(ActionType t) pure {
  return t != ActionType.store && t != ActionType.email;
}

///
unittest {
  assert(severityRank(EventSeverity.info) < severityRank(EventSeverity.fatal));
  assert(isCritical(EventSeverity.error) && !isCritical(EventSeverity.warning));
  assert(!needsValue(Predicate.exists) && needsValue(Predicate.lessThan));
  assert(usesUrl(ActionType.slack) && !usesUrl(ActionType.email) && !usesUrl(ActionType.store));
}
