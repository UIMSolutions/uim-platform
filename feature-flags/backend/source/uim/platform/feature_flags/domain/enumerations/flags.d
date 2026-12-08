/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "NOT_EQUALS", "not-equals" and "notEquals" name the same operator).
module uim.platform.feature_flags.domain.enumerations.flags;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Value type of a flag: the type of its variations.
enum FlagType : string {
  boolean = "boolean", /// the variations "true" and "false"
  string_ = "string", /// 2-20 texts
  number = "number", /// 2-20 numbers
  json = "json" /// 2-20 JSON documents (configuration payloads)
}

/// Lifecycle of a flag: enabled flags are evaluated by their rules,
/// disabled ones serve the off variation, archived ones are retired (they
/// serve the off variation and cannot be changed until restored).
enum FlagState : string {
  enabled = "enabled",
  disabled = "disabled",
  archived = "archived"
}

/// Landscape of a service instance (sorting, colors, notifications).
enum InstanceEnvironment : string {
  development = "development",
  test = "test",
  staging = "staging",
  production = "production"
}

/// Kind of a targeting rule:
///   identifiers  the identifier of the caller is listed ("direct delivery")
///   percentage   a sticky share of the identifiers (0-100 %)
///   attribute    an attribute of the evaluation context fulfils a condition
enum RuleType : string {
  identifiers = "identifiers",
  percentage = "percentage",
  attribute = "attribute"
}

/// Comparison of an attribute rule (texts ignore case; greaterThan and
/// lessThan compare numbers if both sides are numbers, else texts).
enum RuleOperator : string {
  equals = "equals",
  notEquals = "notEquals",
  in_ = "in", /// one of the values
  notIn = "notIn",
  contains = "contains",
  startsWith = "startsWith",
  endsWith = "endsWith",
  greaterThan = "greaterThan",
  lessThan = "lessThan"
}

/// Why an evaluation served its variation.
enum EvaluationReason : string {
  rule = "rule", /// a targeting rule matched
  fallthrough = "default", /// enabled, no rule matched: the default variation
  off = "off", /// disabled: the off variation
  archived = "archived", /// archived: the off variation
  notFound = "notFound" /// no flag of that name in the instance
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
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
  configuration = "configuration", /// instances, flags, rules
  operation = "operation", /// enabling, disabling, archiving flags
  system = "system" /// start, demo content, housekeeping
}

/// Operators that compare with numbers when possible.
bool isOrdering(RuleOperator op) pure {
  return op == RuleOperator.greaterThan || op == RuleOperator.lessThan;
}

/// Operators that take several values.
bool isSetOperator(RuleOperator op) pure {
  return op == RuleOperator.in_ || op == RuleOperator.notIn;
}

/// Production instances get stricter notifications (e.g. expired flags are urgent).
bool isProduction(InstanceEnvironment e) pure {
  return e == InstanceEnvironment.production;
}

///
unittest {
  assert(isOrdering(RuleOperator.lessThan) && !isOrdering(RuleOperator.equals));
  assert(isSetOperator(RuleOperator.notIn) && !isSetOperator(RuleOperator.contains));
  assert(isProduction(InstanceEnvironment.production) && !isProduction(InstanceEnvironment.staging));
  assert(cast(string) RuleOperator.in_ == "in" && cast(string) EvaluationReason.fallthrough == "default");
}
