/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The action catalog (IManageActions): unique names; actions used by
/// automation rules cannot be deleted.
module uim.platform.situation_automation.application.usecases.actions;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class ManageActionsUseCase : ResourceInteractor!(SituationAction, SituationActionId, ActionInput), IManageActions {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISituationAutomationRepository!(SituationAction, SituationActionId) store() {
    return repos.actions;
  }

  protected override string term() {
    return "action";
  }

  protected override string eventPrefix() {
    return "action";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override ActionInput toInput(const SituationAction e) {
    return inputOf!ActionInput(e);
  }

  protected override void fromInput(TenantId t, ref SituationAction e, ActionInput i, bool creating, const Caller caller) {
    assignInput(e, i);
  }

  protected override void beforeSave(TenantId t, ref SituationAction e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.actions.findAll(t), e, "action");
  }

  protected override Json beforeRemove(TenantId t, const SituationAction e, const Caller caller) {
    auto used = repos.rules.countByReference(t, "actionId", e.id.value);
    if (used > 0)
      throw SituationAutomationException.ruleViolation("rule.actionInUse", e.name, used.to!string);
    return Json.emptyObject;
  }
}
