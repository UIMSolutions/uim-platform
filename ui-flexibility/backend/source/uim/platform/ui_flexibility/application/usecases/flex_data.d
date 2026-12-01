/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The flex data of an application for the caller (what a SAPUI5 app
/// loads at start-up). Key users (Adapt) may preview the draft; without a
/// draft the preview shows the active version.
module uim.platform.ui_flexibility.application.usecases.flex_data;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class FlexDataUseCase : FlxInteractor, IFlexDataService {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  FlexData load(TenantId t, FlexApplicationId app, const Caller caller, bool draft = false) {
    caller.require(readScope);
    auto a = required(repos.applications.findById(t, app), "application", app.value);
    auto served = activeVersion(t, app);
    auto previewing = false;
    if (draft) {
      caller.require(adaptScope);
      auto d = draftVersion(t, app);
      if (!d.isNull) {
        served = d;
        previewing = true;
      }
    }
    return assembleFlexData(a, served, previewing, caller.user.value, a.isServedAt(now),
      repos.changes.findByReference(t, "applicationId", app.value),
      repos.variants.findByReference(t, "applicationId", app.value),
      repos.personalizations.findByReference(t, "applicationId", app.value));
  }
}
