/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A situation: one occurrence of a template for a business object (e.g.
/// purchase order 4500001234 will be delivered late). It is processed by
/// people (assigned, started, escalated, resolved or dismissed) or resolved
/// automatically by a rule of its template.
module uim.platform.situation_automation.domain.entities.situation;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct Situation {
  mixin TenantEntity!SituationId;

  SituationTemplateId situationTemplateId;
  string name; /// short title
  string description;
  string entityId; /// key of the business object, e.g. "4500001234"
  string contextData; /// JSON object: the facts of the situation (rule conditions read them)
  SituationSeverity severity = SituationSeverity.medium;
  string assignedTo; /// processor (user id)
  // state (computed)
  string entityType; /// from the template
  SituationStatus status = SituationStatus.open;
  string statusMessage;
  ResolutionType resolution = ResolutionType.none;
  SituationActionId actionId; /// the action that resolved it
  AutomationRuleId ruleId; /// the rule that resolved it automatically
  string resolvedBy;
  long detectedAt;
  long dueAt; /// 0 = no target time
  long resolvedAt;
  long statusChangedAt;

  bool isClosed() const {
    return status.isClosed;
  }

  /// Not closed and past its target time.
  bool isOverdue(long now) const {
    return !isClosed && dueAt > 0 && now > dueAt;
  }

  /// The facts as JSON object (empty object if there are none).
  Json context() const {
    auto j = jsonOrUndefined(contextData);
    return j.isObject ? j : Json.emptyObject;
  }

  void validate() const {
    requireId(situationTemplateId.value, "situationTemplateId");
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(entityId, 100, "entityId");
    requireJson(contextData, JsonKind.object, "contextData");
    requireMaxLength(assignedTo, maxIdLength, "assignedTo");
    requireMaxLength(statusMessage, 1000, "statusMessage");
  }
}

///
unittest {
  Situation s;
  s.situationTemplateId = SituationTemplateId("late-delivery");
  s.name = "PO 4500001234 late";
  s.contextData = `{"delayDays": 5}`;
  s.validate();
  assert(s.context()["delayDays"].get!long == 5);
  s.dueAt = 10;
  assert(s.isOverdue(11) && !s.isOverdue(10));
  s.status = SituationStatus.resolved;
  assert(s.isClosed && !s.isOverdue(11));
  s.contextData = "[1]";
  assert(failsWith(SituationAutomationErrorKind.invalid, () { s.validate(); }), "the context is an object");
}
