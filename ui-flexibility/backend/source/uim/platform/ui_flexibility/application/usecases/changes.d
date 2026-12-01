/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// UI changes in the layers.
///
///   USER        the caller's own changes (Personalize); others' only with Admin
///   CUSTOMER    key user changes (Adapt); always in the draft — the draft is
///               opened (copied from the active version) on the first change;
///               changes of active and inactive versions are read only
///   VENDOR, PARTNER, CUSTOMER_BASE   delivered content (Manage)
///
/// The application must be active and accept the layer; the number of
/// changes per application is limited (maxChangesPerApplication).
module uim.platform.ui_flexibility.application.usecases.changes;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class ManageChangesUseCase : ResourceInteractor!(FlexChange, FlexChangeId, ChangeInput), IManageChanges {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFlxRepository!(FlexChange, FlexChangeId) store() {
    return repos.changes;
  }

  protected override string term() {
    return "change";
  }

  protected override string eventPrefix() {
    return "change";
  }

  protected override string[] immutableAttributes() {
    return ["applicationId", "layer", "userId"];
  }

  protected override ChangeInput toInput(const FlexChange e) {
    return ChangeInput(e.applicationId.value, cast(string) e.layer, e.changeType, e.selector, e.controlType, e.content,
      e.dependentSelectors.dup, e.userId);
  }

  protected override void fromInput(TenantId t, ref FlexChange e, ChangeInput i, bool creating, const Caller caller) {
    if (creating) {
      auto app = applicationOf(t, i.applicationId);
      e.applicationId = app.id;
      e.layer = parseDomainEnumOr!FlexLayer(i.layer, FlexLayer.customer, "layer");
      caller.require(layerScope(e.layer));
      requireAccepts(app, e.layer);
      if (repos.changes.countByReference(t, "applicationId", app.id.value) >= policy.maxChangesPerApplication)
        throw FlxException.ruleViolation("rule.tooManyChanges", app.id.value, policy.maxChangesPerApplication.to!string);
      if (e.layer == FlexLayer.user)
        e.userId = ownerFor(i.userId, caller);
      else if (i.userId.strip.length)
        throw FlxException.invalid("error.userIdLayer");
    }
    e.changeType = i.changeType.strip;
    e.selector = i.selector.strip;
    e.controlType = i.controlType.strip;
    e.content = canonicalJsonObject(i.content, "content", policy.maxContentBytes);
    e.dependentSelectors = i.dependentSelectors.map!(s => s.strip).filter!(s => s.length > 0).array;
    if (creating && e.isVersioned) {
      // open the draft only for a valid change
      e.versionId = FlexVersionId("pending");
      e.validate(policy.maxContentBytes);
      e.versionId = ensureDraft(t, e.applicationId, caller.user).id;
    }
  }

  protected override void check(TenantId t, const FlexChange e) {
    e.validate(policy.maxContentBytes);
  }

  protected override bool visible(const FlexChange e, const Caller caller) {
    return e.layer != FlexLayer.user || caller.isOwnerOrAdmin(e.userId);
  }

  protected override void authorizeWrite(TenantId t, const FlexChange e, const Caller caller) {
    caller.require(layerScope(e.layer));
    if (e.layer == FlexLayer.user && !caller.isOwnerOrAdmin(e.userId))
      throw FlxException.forbidden("error.otherUser");
    if (e.isVersioned && !e.versionId.isNull && repos.versions.existsById(t, e.versionId))
      requireDraft(t, e.versionId);
  }
}
