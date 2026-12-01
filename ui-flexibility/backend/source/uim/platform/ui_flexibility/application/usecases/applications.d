/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The application registry (Manage). Deleting an application removes all
/// of its content: changes, variants, versions and personalization.
module uim.platform.ui_flexibility.application.usecases.applications;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class ManageApplicationsUseCase : ResourceInteractor!(FlexApplication, FlexApplicationId, ApplicationInput),
IManageApplications {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFlxRepository!(FlexApplication, FlexApplicationId) store() {
    return repos.applications;
  }

  protected override string term() {
    return "application";
  }

  protected override string eventPrefix() {
    return "application";
  }

  protected override ApplicationInput toInput(const FlexApplication e) {
    return ApplicationInput(e.name, e.description, e.namespace, e.appVersion, e.owner, cast(string) e.status,
      e.adaptationEnabled, e.personalizationEnabled, isoDateText(e.validFrom), isoDateText(e.validTo));
  }

  protected override void fromInput(TenantId t, ref FlexApplication e, ApplicationInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.namespace = i.namespace.strip;
    e.appVersion = i.appVersion.strip;
    e.owner = i.owner.strip;
    e.status = parseDomainEnumOr!FlexApplicationStatus(i.status, FlexApplicationStatus.active, "status");
    e.adaptationEnabled = i.adaptationEnabled;
    e.personalizationEnabled = i.personalizationEnabled;
    e.validFrom = parseIsoTime(i.validFrom, "validFrom");
    e.validTo = parseIsoTime(i.validTo, "validTo");
  }

  protected override void authorizeWrite(TenantId t, const FlexApplication e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override Json beforeRemove(TenantId t, const FlexApplication e, const Caller caller) {
    auto app = e.id.value;
    auto j = Json.emptyObject;
    j["changes"] = repos.changes.removeByReference(t, "applicationId", app);
    j["variants"] = repos.variants.removeByReference(t, "applicationId", app);
    j["versions"] = repos.versions.removeByReference(t, "applicationId", app);
    j["personalizations"] = repos.personalizations.removeByReference(t, "applicationId", app);
    return j;
  }
}
