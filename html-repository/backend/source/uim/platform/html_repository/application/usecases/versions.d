/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Versions of an application (IManageVersions): unique semantic version
/// codes per application; only drafts change (their description, entry point
/// and files); the active version cannot be deleted; archiving and copying.
module uim.platform.html_repository.application.usecases.versions;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ManageVersionsUseCase : ResourceInteractor!(AppVersion, AppVersionId, VersionInput), IManageVersions {
  protected IFileContentStore contents;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IFileContentStore contents) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "ManageVersionsUseCase needs a file content store");
    this.contents = contents;
  }

  protected override IHtmlRepositoryRepository!(AppVersion, AppVersionId) store() {
    return repos.versions;
  }

  protected override string term() {
    return "version";
  }

  protected override string eventPrefix() {
    return "version";
  }

  protected override string writeScope() {
    return deployScope;
  }

  protected override string[] immutableAttributes() {
    return ["appId", "versionCode"];
  }

  protected override VersionInput toInput(const AppVersion e) {
    return inputOf!VersionInput(e);
  }

  protected override Json auditData(const AppVersion e) {
    return Json(["name": Json(e.versionCode), "appId": Json(e.appId.value), "status": Json(cast(string) e.status)]);
  }

  protected override void fromInput(TenantId t, ref AppVersion e, VersionInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    e.entryPoint = normalizeFilePath(e.entryPoint);
    if (e.entryPoint.length == 0)
      e.entryPoint = defaultEntryPoint;
    if (!creating)
      return;
    auto app = appOf(t, e.appId.value);
    e.appHostId = app.appHostId;
    e.status = VersionStatus.draft;
    e.statusChangedAt = now;
  }

  protected override void beforeSave(TenantId t, ref AppVersion e, bool creating, const string[] changed, const Caller caller) {
    if (!creating && !e.isEditable && changed.canFind("entryPoint"))
      throw HtmlRepositoryException.ruleViolation("rule.versionReadOnly", e.versionCode,
        "@versionStatus." ~ cast(string) e.status);
    requireUniqueCode(t, e);
  }

  /// The active version serves the content: it cannot go; the files go with the version.
  protected override Json beforeRemove(TenantId t, const AppVersion e, const Caller caller) {
    if (e.isActive)
      throw HtmlRepositoryException.ruleViolation("rule.versionActive", e.versionCode);
    auto files = repos.files.findByReference(t, "versionId", e.id.value);
    foreach (f; files)
      contents.remove(t, f.id.value);
    repos.files.removeByReference(t, "versionId", e.id.value);
    return Json(["files": Json(files.length)]);
  }

  AppVersion archive(TenantId t, AppVersionId id, const Caller caller) {
    caller.require(deployScope);
    auto v = get(t, id, caller);
    if (!canTransition(v.status, VersionStatus.archived))
      throw HtmlRepositoryException.ruleViolation("rule.versionTransition", v.versionCode,
        "@versionStatus." ~ cast(string) v.status, "@versionStatus.archived");
    v.status = VersionStatus.archived;
    v.statusChangedAt = now;
    stampUpdated(v, caller.user, now);
    repos.versions.save(v);
    emit("version.archived", t, caller.user, v.id.value, auditData(v));
    return v;
  }

  AppVersion copy(TenantId t, AppVersionId id, string versionCode, const Caller caller) {
    caller.require(deployScope);
    auto source = get(t, id, caller);
    AppVersion v;
    stampCreated!(AppVersion, AppVersionId)(v, t, caller.user, newResourceId(), nextTime);
    v.appId = source.appId;
    v.appHostId = source.appHostId;
    v.versionCode = versionCode.strip;
    v.description = source.description;
    v.entryPoint = source.entryPoint;
    v.status = VersionStatus.draft;
    v.statusChangedAt = now;
    v.validate();
    requireUniqueCode(t, v);
    auto files = repos.files.findByReference(t, "versionId", source.id.value);
    auto host = hostOf(t, v.appHostId.value);
    auto bytes = files.map!(f => f.size).sum;
    if (repos.files.bytesByReference(t, "appHostId", host.id.value) + bytes > host.sizeLimitBytes)
      throw HtmlRepositoryException.ruleViolation("rule.hostSizeLimit", host.name, host.sizeLimitMb.to!string);
    if (policy.maxTenantFileBytes > 0 && repos.files.totalBytes(t) + bytes > policy.maxTenantFileBytes)
      throw HtmlRepositoryException.ruleViolation("rule.quotaFileBytes", t.value, policy.maxTenantFileBytes.to!string);
    batch(() {
      foreach (f; files) {
        auto data = contents.read(t, f.id.value);
        if (data is null)
          continue;
        AppFile c = f;
        stampCreated!(AppFile, AppFileId)(c, t, caller.user, newResourceId(), nextTime);
        c.versionId = v.id;
        contents.write(t, c.id.value, data);
        repos.files.save(c);
        v.fileCount++;
        v.totalBytes += c.size;
      }
      repos.versions.save(v);
    });
    auto data = auditData(v);
    data["source"] = source.versionCode;
    data["files"] = v.fileCount;
    emit("version.copied", t, caller.user, v.id.value, data);
    return v;
  }

  private void requireUniqueCode(TenantId t, const AppVersion e) {
    foreach (o; repos.versions.findByReference(t, "appId", e.appId.value))
      if (o.id != e.id && o.versionCode == e.versionCode)
        throw HtmlRepositoryException.conflict("rule.versionExists", appOf(t, e.appId.value).name, e.versionCode);
  }
}
