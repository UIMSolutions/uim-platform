/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-user personalization (Personalize): settings per application, user,
/// control and aspect. Users see and change only their own settings; Admin
/// may act for other users (support). Reset removes the whole
/// personalization of a user for an app: settings, USER layer changes and
/// USER layer variants.
module uim.platform.ui_flexibility.application.usecases.personalizations;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class ManagePersonalizationsUseCase : ResourceInteractor!(FlexPersonalization, FlexPersonalizationId,
  PersonalizationInput), IManagePersonalizations {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFlxRepository!(FlexPersonalization, FlexPersonalizationId) store() {
    return repos.personalizations;
  }

  protected override string term() {
    return "personalization";
  }

  protected override string eventPrefix() {
    return "personalization";
  }

  protected override string[] immutableAttributes() {
    return ["applicationId", "userId", "controlId", "aspect"];
  }

  protected override PersonalizationInput toInput(const FlexPersonalization e) {
    return PersonalizationInput(e.applicationId.value, e.userId, e.controlId, cast(string) e.scope_, e.aspect, e.content);
  }

  protected override void fromInput(TenantId t, ref FlexPersonalization e, PersonalizationInput i, bool creating,
    const Caller caller) {
    if (creating) {
      auto app = applicationOf(t, i.applicationId);
      caller.require(personalizeScope);
      requireAccepts(app, FlexLayer.user);
      e.applicationId = app.id;
      e.userId = ownerFor(i.userId, caller);
      e.controlId = i.controlId.strip;
      e.aspect = i.aspect.strip.length ? i.aspect.strip : "columns";
    }
    e.scope_ = parseDomainEnumOr!FlexPersonalizationScope(i.scope_, FlexPersonalizationScope.control, "scope");
    e.content = canonicalJsonObject(i.content, "content", policy.maxContentBytes);
  }

  protected override void check(TenantId t, const FlexPersonalization e) {
    e.validate(policy.maxContentBytes);
  }

  protected override bool visible(const FlexPersonalization e, const Caller caller) {
    return caller.isOwnerOrAdmin(e.userId);
  }

  protected override void authorizeWrite(TenantId t, const FlexPersonalization e, const Caller caller) {
    caller.require(personalizeScope);
    if (!caller.isOwnerOrAdmin(e.userId))
      throw FlxException.forbidden("error.otherUser");
  }

  protected override void beforeSave(TenantId t, ref FlexPersonalization e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating)
      return;
    foreach (o; repos.personalizations.findByReference(t, "applicationId", e.applicationId.value))
      if (o.naturalKey == e.naturalKey)
        throw FlxException.conflict("rule.personalizationExists", e.controlId, e.aspect, o.id.value);
  }

  ResetResult reset(TenantId t, FlexApplicationId app, string user, const Caller caller) {
    caller.require(personalizeScope);
    required(repos.applications.findById(t, app), "application", app.value);
    auto owner = ownerFor(user, caller);
    ResetResult r;
    r.applicationId = app.value;
    r.userId = owner;
    batch(() {
      foreach (p; repos.personalizations.findByReference(t, "applicationId", app.value))
        if (p.userId == owner && repos.personalizations.removeById(t, p.id))
          r.personalizations++;
      foreach (c; repos.changes.findByReference(t, "applicationId", app.value))
        if (c.layer == FlexLayer.user && c.userId == owner && repos.changes.removeById(t, c.id))
          r.changes++;
      foreach (v; repos.variants.findByReference(t, "applicationId", app.value))
        if (v.layer == FlexLayer.user && v.userId == owner && repos.variants.removeById(t, v.id))
          r.variants++;
    });
    emit("personalization.reset", t, caller.user, owner, Json([
        "applicationId": Json(app.value), "personalizations": Json(r.personalizations),
        "changes": Json(r.changes), "variants": Json(r.variants)
      ]));
    return r;
  }
}
