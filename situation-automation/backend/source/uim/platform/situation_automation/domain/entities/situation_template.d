/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A situation template: describes a business situation that needs
/// attention (a delayed delivery, low stock, an overdue invoice), its
/// default severity, the business object it is about and the target time to
/// resolve it. Only active templates detect situations; its automation rules
/// reference it.
module uim.platform.situation_automation.domain.entities.situation_template;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Longest target time to resolve a situation (one year).
enum int maxResolutionHours = 8760;

struct SituationTemplate {
  mixin TenantEntity!SituationTemplateId;

  string name;
  string description;
  SituationCategory category = SituationCategory.custom;
  SituationSeverity severity = SituationSeverity.medium; /// default of new situations
  string entityType; /// business object type, e.g. "PurchaseOrder"
  string sourceSystem; /// system that reports the situations, e.g. "S4H-100"
  int resolutionHours = 24; /// target time to resolve; 0 = none
  string[] labels;
  // state (activate / deactivate)
  TemplateStatus status = TemplateStatus.draft;

  bool isActive() const {
    return status == TemplateStatus.active;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(entityType, 100, "entityType");
    requireMaxLength(sourceSystem, 100, "sourceSystem");
    requireRange(resolutionHours, 0, maxResolutionHours, "resolutionHours");
    foreach (l; labels)
      requireMaxLength(l, 100, "labels");
  }
}

///
unittest {
  SituationTemplate t;
  t.id = SituationTemplateId("late-delivery");
  t.name = "Delayed Delivery";
  t.validate();
  assert(!t.isActive);
  t.status = TemplateStatus.active;
  assert(t.isActive);
  t.resolutionHours = -1;
  assert(failsWith(SituationAutomationErrorKind.invalid, () { t.validate(); }));
}
