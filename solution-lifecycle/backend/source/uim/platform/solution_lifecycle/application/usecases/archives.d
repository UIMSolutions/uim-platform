/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// MTA archives (IManageArchives): the deployment descriptor supplies id,
/// version, modules and dependencies; without one id and version must be
/// given. The archive holds the facts; the .mtar itself may be kept in the
/// file storage (see usecases.files).
module uim.platform.solution_lifecycle.application.usecases.archives;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class ManageArchivesUseCase : ResourceInteractor!(MtaArchive, MtaArchiveId, ArchiveInput), IManageArchives {
  this(SolutionLifecycleRepositories repos, IClock clock, IAuditTrail audit, ISolutionLifecycleUnitOfWork unitOfWork, SolutionLifecyclePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISolutionLifecycleRepository!(MtaArchive, MtaArchiveId) store() {
    return repos.archives;
  }

  protected override string term() {
    return "archive";
  }

  protected override string eventPrefix() {
    return "archive";
  }

  protected override string writeScope() {
    return deployScope;
  }

  /// What identifies the content.
  protected override string[] immutableAttributes() {
    return ["mtaId", "mtaVersion", "namespace_", "descriptor", "checksum", "fileSizeBytes"];
  }

  protected override ArchiveInput toInput(const MtaArchive e) {
    return inputOf!ArchiveInput(e);
  }

  protected override void fromInput(TenantId t, ref MtaArchive e, ArchiveInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (!creating)
      return;
    auto d = parseDescriptor(e.descriptor);
    if (d.id.length) {
      static void same(string field, string given, string described) {
        if (given.length && given != described)
          throw SolutionLifecycleException.invalid("error.descriptorMismatch", "@field." ~ field, given, described);
      }

      same("mtaId", e.mtaId, d.id);
      same("mtaVersion", e.mtaVersion, d.version_);
      e.mtaId = d.id;
      e.mtaVersion = d.version_;
      if (e.description.length == 0)
        e.description = d.description;
      e.modules = d.modules;
      e.providedDependencies = d.provided;
      e.requiredDependencies = d.resources;
      e.validated = true;
    }
    if (e.fileName.length == 0 && e.mtaId.length)
      e.fileName = e.mtaId ~ "_" ~ e.mtaVersion ~ ".mtar";
  }

  protected override void beforeSave(TenantId t, ref MtaArchive e, bool creating, const string[] changed,
    const Caller caller) {
    if (creating && repos.archives.findByReference(t, "mtaId", e.mtaId)
      .any!(a => a.namespace_ == e.namespace_ && compareVersions(a.mtaVersion, e.mtaVersion) == 0))
      throw SolutionLifecycleException.conflict("rule.archiveExists", e.mtaId, e.mtaVersion);
  }

  override void remove(TenantId t, MtaArchiveId id, const Caller caller) {
    caller.require(manageScope);
    super.remove(t, id, caller);
  }

  protected override Json beforeRemove(TenantId t, const MtaArchive e, const Caller caller) {
    auto users = repos.solutions.countByReference(t, "archiveId", e.id.value)
      + repos.operations.findByReference(t, "archiveId", e.id.value).count!(o => o.isActive);
    if (users > 0)
      throw SolutionLifecycleException.ruleViolation("rule.archiveInUse", e.mtaId ~ " " ~ e.mtaVersion, users.to!string);
    return Json.emptyObject;
  }

  protected override Json auditData(const MtaArchive e) {
    return Json(["name": Json(e.mtaId ~ " " ~ e.mtaVersion)]);
  }
}
