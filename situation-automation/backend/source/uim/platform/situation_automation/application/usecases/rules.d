/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Automation rules (IManageRules): a rule belongs to one template, runs an
/// active action of the catalog, has a unique name within its template and
/// counts against the quota of active rules.
module uim.platform.situation_automation.application.usecases.rules;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class ManageRulesUseCase : ResourceInteractor!(AutomationRule, AutomationRuleId, RuleInput), IManageRules {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISituationAutomationRepository!(AutomationRule, AutomationRuleId) store() {
    return repos.rules;
  }

  protected override string term() {
    return "automationRule";
  }

  protected override string eventPrefix() {
    return "automationRule";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override string[] immutableAttributes() {
    return ["situationTemplateId"];
  }

  protected override RuleInput toInput(const AutomationRule e) {
    return inputOf!RuleInput(e);
  }

  protected override Json auditData(const AutomationRule e) {
    return Json(["name": Json(e.name), "situationTemplateId": Json(e.situationTemplateId.value),
      "actionId": Json(e.actionId.value)]);
  }

  protected override void fromInput(TenantId t, ref AutomationRule e, RuleInput i, bool creating, const Caller caller) {
    auto previousAction = e.actionId;
    assignInput(e, i);
    if (creating)
      templateOf(t, e.situationTemplateId.value);
    if (creating || e.actionId != previousAction) {
      auto a = actionOf(t, e.actionId.value);
      if (!a.isActive)
        throw SituationAutomationException.ruleViolation("rule.actionInactive", a.name);
    }
  }

  protected override void beforeSave(TenantId t, ref AutomationRule e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = repos.rules.findByReference(t, "situationTemplateId", e.situationTemplateId.value);
    requireUniqueName(others, e, "automationRule");
    if (e.isActive && (creating || changed.canFind("status"))) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.rules, repos.rules.countActive(t)))
        throw SituationAutomationException.ruleViolation("rule.quotaRules", t.value, q.rules.to!string);
    }
  }
}
