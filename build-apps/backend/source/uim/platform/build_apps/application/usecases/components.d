/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The palette of UI components, shared by all applications of the tenant.
module uim.platform.build_apps.application.usecases.components;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

class ManageComponentsUseCase : ResourceInteractor!(UIComponent, UIComponentId, ComponentInput), IManageComponents {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(UIComponent, UIComponentId) store() {
    return repos.components;
  }

  protected override string term() {
    return "component";
  }

  protected override string eventPrefix() {
    return "component";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override ComponentInput toInput(const UIComponent e) {
    return inputOf!ComponentInput(e);
  }

  protected override void fromInput(TenantId t, ref UIComponent e, ComponentInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.version_.length == 0)
      e.version_ = "1.0.0";
  }

  protected override void beforeSave(TenantId t, ref UIComponent e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.components.findAll(t), e, "component");
  }

  protected override Json beforeRemove(TenantId t, const UIComponent e, const Caller caller) {
    auto used = repos.pages.findAll(t).count!(p => p.componentIds.canFind(e.id.value));
    if (used > 0)
      throw BuildAppsException.ruleViolation("rule.componentInUse", e.name, used.to!string);
    return Json.emptyObject;
  }
}
