/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Situation templates (IManageTemplates): unique names, plan quota,
/// activation, and deletion only without open situations.
module uim.platform.situation_automation.application.usecases.templates;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class ManageTemplatesUseCase : ResourceInteractor!(SituationTemplate, SituationTemplateId, TemplateInput), IManageTemplates {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISituationAutomationRepository!(SituationTemplate, SituationTemplateId) store() {
    return repos.templates;
  }

  protected override string term() {
    return "template";
  }

  protected override string eventPrefix() {
    return "template";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override TemplateInput toInput(const SituationTemplate e) {
    return inputOf!TemplateInput(e);
  }

  protected override void fromInput(TenantId t, ref SituationTemplate e, TemplateInput i, bool creating, const Caller caller) {
    assignInput(e, i);
  }

  protected override void beforeSave(TenantId t, ref SituationTemplate e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.templates.findAll(t), e, "template");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.templates, repos.templates.countAll(t)))
        throw SituationAutomationException.ruleViolation("rule.quotaTemplates", t.value, q.templates.to!string);
    }
  }

  /// Refused while situations are open; closed situations and the rules go with it.
  protected override Json beforeRemove(TenantId t, const SituationTemplate e, const Caller caller) {
    auto open = repos.situations.countOpen(t, e.id);
    if (open > 0)
      throw SituationAutomationException.ruleViolation("rule.templateOpen", e.name, open.to!string);
    auto situations = repos.situations.removeByReference(t, "situationTemplateId", e.id.value);
    auto rules = repos.rules.removeByReference(t, "situationTemplateId", e.id.value);
    return Json(["situations": Json(situations), "rules": Json(rules)]);
  }

  SituationTemplate activate(TenantId t, SituationTemplateId id, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    if (e.isActive)
      throw SituationAutomationException.ruleViolation("rule.templateActive", e.name);
    e.status = TemplateStatus.active;
    return switchState(t, e, "template.activated", caller);
  }

  SituationTemplate deactivate(TenantId t, SituationTemplateId id, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    if (!e.isActive)
      throw SituationAutomationException.ruleViolation("rule.templateInactive", e.name);
    e.status = TemplateStatus.inactive;
    return switchState(t, e, "template.deactivated", caller);
  }

  private SituationTemplate switchState(TenantId t, SituationTemplate e, string event, const Caller caller) {
    stampUpdated(e, caller.user, now);
    repos.templates.save(e);
    emit(event, t, caller.user, e.id.value, auditData(e));
    return e;
  }
}
