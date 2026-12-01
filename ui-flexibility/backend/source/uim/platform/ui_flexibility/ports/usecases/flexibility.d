/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the flexibility services.
module uim.platform.ui_flexibility.ports.usecases.flexibility;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

interface IManageApplications : IManageResource!(FlexApplication, FlexApplicationId, ApplicationInput) {
}

interface IManageChanges : IManageResource!(FlexChange, FlexChangeId, ChangeInput) {
}

interface IManageVariants : IManageResource!(FlexVariant, FlexVariantId, VariantInput) {
}

/// Versions of the CUSTOMER layer. create() opens the draft (a copy of the
/// active version); there is at most one draft per application.
interface IManageVersions : IManageResource!(FlexVersion, FlexVersionId, VersionInput) {
  /// The draft of the application (created on demand if create is set; isNull otherwise).
  FlexVersion draftOf(TenantId t, FlexApplicationId app, const Caller caller, bool create);
  /// The active version (isNull if nothing was activated yet).
  FlexVersion activeOf(TenantId t, FlexApplicationId app);
  /// Activate the draft or reactivate an inactive version (Publish).
  FlexVersion activate(TenantId t, FlexVersionId id, const Caller caller, string title = "");
  /// Remove the draft and its content (Publish).
  DiscardResult discardDraft(TenantId t, FlexApplicationId app, const Caller caller);
}

interface IManagePersonalizations : IManageResource!(FlexPersonalization, FlexPersonalizationId, PersonalizationInput) {
  /// Remove the personalization of a user for an app: settings, USER layer
  /// changes and variants ("" = the caller; others need Admin).
  ResetResult reset(TenantId t, FlexApplicationId app, string user, const Caller caller);
}

interface IFlexDataService {
  /// The flex data of the app for the caller; draft = preview the draft (Adapt).
  FlexData load(TenantId t, FlexApplicationId app, const Caller caller, bool draft = false);
}
