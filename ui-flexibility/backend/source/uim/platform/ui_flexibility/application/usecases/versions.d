/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Versions of the key user adaptation (CUSTOMER layer).
///
///   create      open the draft (Adapt) — a copy of the active version; one
///               draft per application
///   update      title and description
///   activate    the draft gets the next version number and becomes active;
///               an inactive version can be reactivated while there is no
///               draft (Publish). The previous active version turns inactive;
///               inactive versions beyond keepInactiveVersions are removed.
///   discard     remove the draft with its content (Adapt)
///   delete      a draft (= discard, Adapt) or an inactive version (Publish);
///               the active version cannot be deleted
module uim.platform.ui_flexibility.application.usecases.versions;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

class ManageVersionsUseCase : ResourceInteractor!(FlexVersion, FlexVersionId, VersionInput), IManageVersions {
  this(FlxRepositories repos, IClock clock, IAuditTrail audit, IFlxUnitOfWork unitOfWork, FlxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFlxRepository!(FlexVersion, FlexVersionId) store() {
    return repos.versions;
  }

  protected override string term() {
    return "version";
  }

  protected override string eventPrefix() {
    return "version";
  }

  protected override string[] immutableAttributes() {
    return ["applicationId"];
  }

  protected override VersionInput toInput(const FlexVersion e) {
    return VersionInput(e.applicationId.value, e.title, e.description);
  }

  protected override void fromInput(TenantId t, ref FlexVersion e, VersionInput i, bool creating, const Caller caller) {
    if (creating) {
      auto app = applicationOf(t, i.applicationId);
      requireAccepts(app, FlexLayer.customer);
      e.applicationId = app.id;
      e.status = FlexVersionStatus.draft;
      e.basedOnVersionId = activeVersion(t, app.id).id;
    }
    e.title = i.title.strip;
    e.description = i.description.strip;
  }

  protected override void authorizeWrite(TenantId t, const FlexVersion e, const Caller caller) {
    caller.require(e.isDraft ? adaptScope : publishScope);
  }

  protected override void beforeSave(TenantId t, ref FlexVersion e, bool creating, const string[] changed,
    const Caller caller) {
    if (creating && !draftVersion(t, e.applicationId).isNull)
      throw FlxException.conflict("rule.draftExists", e.applicationId.value);
  }

  protected override void afterCreate(TenantId t, ref FlexVersion e, const Caller caller) {
    if (!e.basedOnVersionId.isNull)
      copyContent(t, e.basedOnVersionId, e.id, caller.user);
  }

  protected override Json beforeRemove(TenantId t, const FlexVersion e, const Caller caller) {
    if (e.isActive)
      throw FlxException.ruleViolation("rule.deleteActive", e.id.value);
    auto j = Json.emptyObject;
    j["changes"] = repos.changes.removeByReference(t, "versionId", e.id.value);
    j["variants"] = repos.variants.removeByReference(t, "versionId", e.id.value);
    j["status"] = cast(string) e.status;
    return j;
  }

  // ── IManageVersions ──────────────────────────────────────────────────────

  FlexVersion draftOf(TenantId t, FlexApplicationId app, const Caller caller, bool create) {
    auto a = required(repos.applications.findById(t, app), "application", app.value);
    if (!create)
      return draftVersion(t, app);
    caller.require(adaptScope);
    requireAccepts(a, FlexLayer.customer);
    return ensureDraft(t, app, caller.user);
  }

  FlexVersion activeOf(TenantId t, FlexApplicationId app) {
    return activeVersion(t, app);
  }

  FlexVersion activate(TenantId t, FlexVersionId id, const Caller caller, string title = "") {
    caller.require(publishScope);
    auto v = get(t, id, caller);
    if (v.isActive)
      throw FlxException.ruleViolation("rule.alreadyActive", id.value);
    auto app = required(repos.applications.findById(t, v.applicationId), "application", v.applicationId.value);
    if (app.status != FlexApplicationStatus.active)
      throw FlxException.ruleViolation("rule.applicationInactive", app.id.value);
    auto reactivation = !v.isDraft;
    if (reactivation && !draftVersion(t, v.applicationId).isNull)
      throw FlxException.ruleViolation("rule.draftPending", v.applicationId.value);

    auto versions = repos.versions.findByReference(t, "applicationId", v.applicationId.value);
    long pruned;
    batch(() {
      foreach (other; versions)
        if (other.isActive) {
          other.status = FlexVersionStatus.inactive;
          stampUpdated(other, caller.user, now);
          repos.versions.save(other);
        }
      if (v.isDraft) {
        long highest;
        foreach (other; versions)
          highest = max(highest, other.versionNumber);
        v.versionNumber = highest + 1;
      }
      v.status = FlexVersionStatus.active;
      if (title.strip.length)
        v.title = title.strip;
      v.activatedAt = now;
      v.activatedBy = caller.user.value;
      v.validate();
      stampUpdated(v, caller.user, now);
      repos.versions.save(v);
      pruned = pruneInactive(t, v.applicationId);
    });
    emit(reactivation ? "version.reactivated" : "version.activated", t, caller.user, v.id.value, Json([
        "applicationId": Json(v.applicationId.value), "versionNumber": Json(v.versionNumber),
        "pruned": Json(pruned)
      ]));
    return v;
  }

  DiscardResult discardDraft(TenantId t, FlexApplicationId app, const Caller caller) {
    caller.require(adaptScope);
    required(repos.applications.findById(t, app), "application", app.value);
    auto d = draftVersion(t, app);
    if (d.isNull)
      throw FlxException.notFound("draft", app.value);
    auto r = removeVersion(t, d);
    emit("draft.discarded", t, caller.user, d.id.value, Json([
        "applicationId": Json(app.value), "changes": Json(r.changes), "variants": Json(r.variants)
      ]));
    return r;
  }

  /// Keep the newest keepInactiveVersions inactive versions; returns the number removed.
  protected long pruneInactive(TenantId t, FlexApplicationId app) {
    auto inactive = repos.versions.findByReference(t, "applicationId", app.value)
      .filter!(x => x.status == FlexVersionStatus.inactive).array;
    if (inactive.length <= policy.keepInactiveVersions)
      return 0;
    inactive.sort!((a, b) => a.versionNumber < b.versionNumber);
    long n;
    foreach (old; inactive[0 .. $ - policy.keepInactiveVersions]) {
      removeVersion(t, old);
      n++;
    }
    return n;
  }
}
