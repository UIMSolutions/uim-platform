/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the automation model: situation templates, the situations they
/// detect, the actions that resolve them and the rules that automate this.
module uim.platform.situation_automation.domain.enumerations.automation;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Business area of a situation template.
enum SituationCategory : string {
  financial = "financial",
  logistics = "logistics",
  procurement = "procurement",
  production = "production",
  sales = "sales",
  humanResources = "humanResources",
  maintenance = "maintenance",
  quality = "quality",
  compliance = "compliance",
  custom = "custom"
}

/// Business impact of a situation.
enum SituationSeverity : string {
  low = "low",
  medium = "medium",
  high = "high",
  critical = "critical"
}

/// Lifecycle of a template: only active templates detect new situations.
enum TemplateStatus : string {
  draft = "draft",
  active = "active",
  inactive = "inactive"
}

/// Processing state of a situation.
enum SituationStatus : string {
  open = "open",
  inProgress = "inProgress",
  escalated = "escalated",
  resolved = "resolved",
  dismissed = "dismissed"
}

/// How a situation was closed.
enum ResolutionType : string {
  none = "none",
  manual = "manual", /// a processor resolved it (optionally by running an action)
  automatic = "automatic", /// an automation rule resolved it
  dismissed = "dismissed" /// not relevant
}

/// What an action does.
enum ActionType : string {
  notification = "notification",
  email = "email",
  apiCall = "apiCall",
  webhook = "webhook",
  workflowTrigger = "workflowTrigger",
  dataUpdate = "dataUpdate",
  approval = "approval",
  script = "script"
}

enum ActionStatus : string {
  active = "active",
  inactive = "inactive"
}

enum RuleStatus : string {
  active = "active",
  inactive = "inactive"
}

/// Comparison of a rule condition (field of the situation vs. value).
enum ConditionOperator : string {
  always = "always", /// no condition: every situation of the template
  equals = "equals",
  notEquals = "notEquals",
  contains = "contains",
  startsWith = "startsWith",
  greaterThan = "greaterThan",
  lessThan = "lessThan",
  greaterOrEqual = "greaterOrEqual",
  lessOrEqual = "lessOrEqual",
  isEmpty = "isEmpty",
  isNotEmpty = "isNotEmpty"
}

/// Resolved and dismissed situations are closed.
bool isClosed(SituationStatus s) pure {
  return s == SituationStatus.resolved || s == SituationStatus.dismissed;
}

/// May a situation go from one state to the other?
///
///   open        → inProgress | escalated | resolved | dismissed
///   inProgress  → open | escalated | resolved | dismissed
///   escalated   → inProgress | resolved | dismissed
///   resolved, dismissed → open (reopen)
bool canTransition(SituationStatus from, SituationStatus to) pure {
  if (from == to)
    return false;
  final switch (from) {
  case SituationStatus.open:
    return to != SituationStatus.open;
  case SituationStatus.inProgress:
    return true;
  case SituationStatus.escalated:
    return to != SituationStatus.open;
  case SituationStatus.resolved:
  case SituationStatus.dismissed:
    return to == SituationStatus.open;
  }
}

/// Order of severities (low = 0 … critical = 3).
int severityRank(SituationSeverity s) pure {
  final switch (s) {
  case SituationSeverity.low:
    return 0;
  case SituationSeverity.medium:
    return 1;
  case SituationSeverity.high:
    return 2;
  case SituationSeverity.critical:
    return 3;
  }
}

///
unittest {
  assert(canTransition(SituationStatus.open, SituationStatus.inProgress));
  assert(canTransition(SituationStatus.inProgress, SituationStatus.open));
  assert(!canTransition(SituationStatus.escalated, SituationStatus.open), "escalated goes back to processing");
  assert(canTransition(SituationStatus.resolved, SituationStatus.open) && !canTransition(SituationStatus.resolved, SituationStatus.dismissed));
  assert(!canTransition(SituationStatus.open, SituationStatus.open));
  assert(isClosed(SituationStatus.dismissed) && !isClosed(SituationStatus.escalated));
  assert(severityRank(SituationSeverity.critical) > severityRank(SituationSeverity.high));
}
