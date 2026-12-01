/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Views of variant management controls.
///
///   USER layer     end users (Personalize): private by default, public ones
///                  are visible to everybody but changed only by the author
///   CUSTOMER layer key users (Adapt): public, kept in the draft like changes
///
/// The name is unique per control (persistencyKey), layer and owner (USER)
/// or version (CUSTOMER); one variant per control, layer and owner/version
/// can be the default — marking a new default clears the previous one.
module uim.platform.ui_flexibility.application.usecases.variants;

import std.uni : icmp;
import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class ManageVariantsUseCase : ResourceInteractor!(FlexVariant, FlexVariantId, VariantInput), IManageVariants {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFlxRepository!(FlexVariant, FlexVariantId) store() {
    return repos.variants;
  }

  protected override string term() {
    return "variant";
  }

  protected override string eventPrefix() {
    return "variant";
  }

  protected override string[] immutableAttributes() {
    return ["applicationId", "persistencyKey", "layer", "userId"];
  }

  protected override VariantInput toInput(const FlexVariant e) {
    return VariantInput(e.applicationId.value, e.persistencyKey, cast(string) e.variantType, e.name, e.content,
      cast(string) e.layer, cast(string) e.visibility, e.isDefault, e.executeOnSelect, e.userId);
  }

  protected override void fromInput(TenantId t, ref FlexVariant e, VariantInput i, bool creating, const Caller caller) {
    if (creating) {
      auto app = applicationOf(t, i.applicationId);
      e.applicationId = app.id;
      e.persistencyKey = i.persistencyKey.strip;
      e.layer = parseDomainEnumOr!FlexLayer(i.layer, FlexLayer.user, "layer");
      caller.require(layerScope(e.layer));
      requireAccepts(app, e.layer);
      if (e.layer == FlexLayer.user)
        e.userId = ownerFor(i.userId, caller);
      else if (i.userId.strip.length)
        throw FlxException.invalid("error.userIdLayer");
    }
    e.variantType = parseDomainEnumOr!FlexVariantType(i.variantType, FlexVariantType.filterBar, "variantType");
    e.name = i.name.strip;
    e.content = canonicalJsonObject(i.content, "content", policy.maxContentBytes);
    // delivered and key user variants are for everybody
    e.visibility = e.layer == FlexLayer.user
      ? parseDomainEnumOr!FlexVisibility(i.visibility, FlexVisibility.private_, "visibility") : FlexVisibility.public_;
    e.isDefault = i.isDefault;
    e.executeOnSelect = i.executeOnSelect;
    if (creating && e.isVersioned) {
      e.versionId = FlexVersionId("pending");
      e.validate(policy.maxContentBytes);
      e.versionId = ensureDraft(t, e.applicationId, caller.user).id;
    }
  }

  protected override void check(TenantId t, const FlexVariant e) {
    e.validate(policy.maxContentBytes);
  }

  protected override bool visible(const FlexVariant e, const Caller caller) {
    return e.layer != FlexLayer.user || e.visibility == FlexVisibility.public_ || caller.isOwnerOrAdmin(e.userId);
  }

  protected override void authorizeWrite(TenantId t, const FlexVariant e, const Caller caller) {
    caller.require(layerScope(e.layer));
    if (e.layer == FlexLayer.user && !caller.isOwnerOrAdmin(e.userId))
      throw FlxException.forbidden("error.otherUser");
    if (e.isVersioned && !e.versionId.isNull && repos.versions.existsById(t, e.versionId))
      requireDraft(t, e.versionId);
  }

  /// Variants competing with e for name and default (same control, layer and owner / version).
  protected FlexVariant[] siblings(TenantId t, const FlexVariant e) {
    return repos.variants.findByReference(t, "applicationId", e.applicationId.value)
      .filter!(o => o.id != e.id && o.persistencyKey == e.persistencyKey && o.layer == e.layer
          && (e.layer == FlexLayer.user ? o.userId == e.userId : o.versionId == e.versionId)).array;
  }

  protected override void beforeSave(TenantId t, ref FlexVariant e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = siblings(t, e);
    foreach (o; others)
      if (icmp(o.name, e.name) == 0)
        throw FlxException.conflict("rule.variantName", e.name, e.persistencyKey);
    if (e.isDefault && (creating || changed.canFind("isDefault")))
      foreach (o; others)
        if (o.isDefault) {
          o.isDefault = false;
          stampUpdated(o, caller.user, now);
          repos.variants.save(o);
        }
  }
}
