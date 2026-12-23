/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The document management: repositories, folders, documents (content,
/// check-out / check-in, versions, lifecycle) and permissions.
///
/// Repositories and permissions are written with Manage; folders and
/// documents with Write (deleting, archiving and restoring needs Manage).
/// Folders and documents only change while their repository is active.
module uim.platform.dms_integration.application.usecases.resources;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// What the content interactors share: input mapping, scope and audit data.
abstract class ContentInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    caller.require(writeScope);
    copyInput(i, e);
  }

  /// The name of a deleted resource, for the audit log and the notifications.
  protected static Json nameData(const TEntity e) {
    static if (__traits(hasMember, TEntity, "name"))
      return Json(["name": Json(e.name)]);
    else
      return Json.emptyObject;
  }

  /// The repository of a folder or document; it must exist and be active.
  protected ContentRepository writableRepository(TenantId t, RepositoryId id) {
    auto r = required(repos.repositories.findById(t, id), "repository", id.value);
    if (!r.writable)
      throw DmsException.ruleViolation("rule.repositoryNotWritable", r.name, "@enum." ~ cast(string) r.status);
    return r;
  }

  /// A folder of the repository ("" is the root and always fine).
  protected Folder folderIn(TenantId t, RepositoryId repository, FolderId id) {
    if (id.isNull)
      return Folder.init;
    auto f = required(repos.folders.findById(t, id), "folder", id.value);
    if (f.repositoryId != repository)
      throw DmsException.ruleViolation("rule.folderRepository", f.name);
    return f;
  }
}

// ── repositories ────────────────────────────────────────────────────────────

class ManageRepositoriesUseCase : ContentInteractor!(ContentRepository, RepositoryId, RepositoryInput), IManageRepositories {
  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDmsRepository!(ContentRepository, RepositoryId) store() {
    return repos.repositories;
  }

  protected override string term() {
    return "repository";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// The content was stored for the type of repository.
  protected override string[] immutableAttributes() {
    return ["repositoryType"];
  }

  protected override void fromInput(TenantId t, ref ContentRepository e, RepositoryInput i, bool creating,
    const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    e.allowedMimeTypes = normalizeLabels(i.allowedMimeTypes, "allowedMimeTypes");
  }

  protected override void beforeSave(TenantId t, ref ContentRepository e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = repos.repositories.findAll(t);
    requireUniqueName(others, e, term);
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.repositories, others.length))
      throw DmsException.ruleViolation("rule.quotaRepositories", t.value, quota.repositories.to!string);
    // the first repository becomes the default; there is only one default
    if (creating && !others.any!(o => o.isDefault))
      e.isDefault = true;
    if (e.isDefault)
      foreach (o; others)
        if (o.id != e.id && o.isDefault) {
          o.isDefault = false;
          stampUpdated(o, caller.user, now);
          repos.repositories.save(o);
        }
    // a changed address or credential needs a new check
    if (["externalUrl", "technicalUser", "cmisVersion", "status"].any!(f => changed.canFind(f)))
      e.lastError = "";
  }

  protected override Json beforeRemove(TenantId t, const ContentRepository e, const Caller caller) {
    auto folders = repos.folders.countByReference(t, "repositoryId", e.id.value);
    auto documents = repos.documents.countByReference(t, "repositoryId", e.id.value);
    if (folders + documents > 0)
      throw DmsException.ruleViolation("rule.repositoryInUse", e.name, folders.to!string, documents.to!string);
    auto data = nameData(e);
    data["permissions"] = repos.permissions.removeByReference(t, "repositoryId", e.id.value);
    return data;
  }

  RepositoryCheckResult check(TenantId t, RepositoryId id, const Caller caller, string language = "en") {
    caller.require(manageScope);
    auto r = get(t, id, caller);
    auto result = recheck(t, r, caller.user);
    result.message = decodeMessage(language, r.lastError);
    return result;
  }

  /// Check and store the outcome (also used by the housekeeping).
  package RepositoryCheckResult recheck(TenantId t, ref ContentRepository r, UserId actor) {
    auto problem = checkRepository(r);
    auto before = r.lastError;
    r.lastCheckedAt = now;
    r.lastError = problem;
    stampUpdated(r, actor, now);
    repos.repositories.save(r);
    if (problem.length && problem != before)
      emit("repository.check.failed", t, actor, r.id.value, Json(["name": Json(r.name)]));
    return RepositoryCheckResult(r.id.value, problem.length == 0, cast(string) r.status);
  }

  RepositoryId defaultRepository(TenantId t) {
    foreach (r; repos.repositories.findAll(t))
      if (r.isDefault)
        return r.id;
    return RepositoryId.init;
  }

  long usedBytes(TenantId t, RepositoryId id) {
    return repositoryUsage(repos, t, id);
  }
}

/// Bytes of the distinct contents (current and versions) of a repository.
long repositoryUsage(DmsRepositories repos, TenantId t, RepositoryId id) {
  bool[string] seen;
  long total;
  void count(string file, long size) {
    if (file.length && file !in seen) {
      seen[file] = true;
      total += size;
    }
  }

  foreach (d; repos.documents.findByReference(t, "repositoryId", id.value))
    count(d.contentFileId.value, d.sizeBytes);
  foreach (v; repos.versions.findByReference(t, "repositoryId", id.value))
    count(v.contentFileId.value, v.sizeBytes);
  return total;
}

// ── folders ─────────────────────────────────────────────────────────────────

class ManageFoldersUseCase : ContentInteractor!(Folder, FolderId, FolderInput), IManageFolders {
  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDmsRepository!(Folder, FolderId) store() {
    return repos.folders;
  }

  protected override string term() {
    return "folder";
  }

  protected override string writeScope() {
    return editScope;
  }

  protected override string[] immutableAttributes() {
    return ["repositoryId"];
  }

  protected override void authorizeWrite(TenantId t, const Folder e, const Caller caller) {
    caller.require(editScope);
    if (e.isSystem && !caller.has(adminScope))
      throw DmsException.ruleViolation("rule.systemFolder", e.name);
    if (!e.repositoryId.isNull)
      writableRepository(t, e.repositoryId);
  }

  protected override void check(TenantId t, const Folder e) {
    e.validate();
    auto parent = folderIn(t, e.repositoryId, e.parentFolderId);
    // the new parent must not lie below the folder
    for (auto p = parent; !p.isNull; p = repos.folders.findById(t, p.parentFolderId))
      if (p.id == e.id || p.depth > maxFolderDepth)
        throw DmsException.ruleViolation("rule.folderCycle", e.name);
    if (!parent.isNull && parent.depth + 1 > maxFolderDepth)
      throw DmsException.ruleViolation("rule.folderDepth", maxFolderDepth.to!string);
  }

  protected override void beforeSave(TenantId t, ref Folder e, bool creating, const string[] changed, const Caller caller) {
    auto siblings = repos.folders.findByReference(t, "repositoryId", e.repositoryId.value)
      .filter!(o => o.parentFolderId == e.parentFolderId).array;
    requireUniqueName(siblings, e, term);
    place(t, e);
    if (!creating && (changed.canFind("name") || changed.canFind("parentFolderId")))
      replaceChildren(t, e, caller.user);
  }

  /// Path and depth from the parent.
  private void place(TenantId t, ref Folder e) {
    auto parent = folderIn(t, e.repositoryId, e.parentFolderId);
    e.depth = parent.isNull ? 0 : parent.depth + 1;
    e.path = (parent.isNull ? "" : parent.path) ~ "/" ~ e.name;
  }

  /// Refresh the paths below a renamed or moved folder.
  private void replaceChildren(TenantId t, const Folder parent, UserId actor) {
    foreach (child; repos.folders.findByReference(t, "parentFolderId", parent.id.value)) {
      child.depth = parent.depth + 1;
      child.path = parent.path ~ "/" ~ child.name;
      stampUpdated(child, actor, now);
      repos.folders.save(child);
      replaceChildren(t, child, actor);
    }
  }

  protected override Json beforeRemove(TenantId t, const Folder e, const Caller caller) {
    auto folders = repos.folders.countByReference(t, "parentFolderId", e.id.value);
    auto documents = repos.documents.countByReference(t, "folderId", e.id.value);
    if (folders + documents > 0)
      throw DmsException.ruleViolation("rule.folderNotEmpty", e.name, folders.to!string, documents.to!string);
    auto data = nameData(e);
    data["permissions"] = repos.permissions.removeByReference(t, "folderId", e.id.value);
    return data;
  }

  override void remove(TenantId t, FolderId id, const Caller caller) {
    caller.require(manageScope);
    super.remove(t, id, caller);
  }

  Folder[] children(TenantId t, RepositoryId repository, FolderId parent, const Caller caller) {
    caller.require(readScope);
    return repos.folders.findByReference(t, "repositoryId", repository.value)
      .filter!(f => f.parentFolderId == parent).array;
  }
}

// ── documents ───────────────────────────────────────────────────────────────

class ManageDocumentsUseCase : ContentInteractor!(Document, DocumentId, DocumentInput), IManageDocuments {
  protected IFileStorage files;
  protected size_t maxBytes;

  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy,
    IFileStorage files, size_t maxBytes = maxStoredFileBytes) {
    super(repos, clock, audit, unitOfWork, policy);
    this.files = files;
    this.maxBytes = maxBytes;
  }

  protected override IDmsRepository!(Document, DocumentId) store() {
    return repos.documents;
  }

  protected override string term() {
    return "document";
  }

  protected override string writeScope() {
    return editScope;
  }

  protected override string[] immutableAttributes() {
    return ["repositoryId"];
  }

  protected override bool visible(const Document e, const Caller caller) {
    return mayAccessDocument(repos, e.tenantId, e, caller, PermissionLevel.read, now);
  }

  /// Write scope, an active repository, a writable folder, the check-out and the permissions.
  protected override void authorizeWrite(TenantId t, const Document e, const Caller caller) {
    caller.require(editScope);
    writableRepository(t, e.repositoryId);
    auto folder = folderIn(t, e.repositoryId, e.folderId);
    if (folder.isReadOnly && !caller.has(manageScope))
      throw DmsException.ruleViolation("rule.folderReadOnly", folder.name);
    requireEditable(e, caller);
    if (!mayAccessDocument(repos, t, e, caller, PermissionLevel.write, now))
      throw DmsException.forbidden("rule.accessDenied", e.name);
  }

  protected override void fromInput(TenantId t, ref Document e, DocumentInput i, bool creating, const Caller caller) {
    if (creating && i.repositoryId.strip.length == 0) {
      auto fallback = defaultRepositoryOf(t);
      if (fallback.isNull)
        throw DmsException.invalid("error.required", "@field.repositoryId");
      i.repositoryId = fallback.value;
    }
    super.fromInput(t, e, i, creating, caller);
    e.tags = normalizeLabels(i.tags, "tags", maxTags);
    e.language = e.language.toLower;
  }

  private RepositoryId defaultRepositoryOf(TenantId t) {
    foreach (r; repos.repositories.findAll(t))
      if (r.isDefault)
        return r.id;
    return RepositoryId.init;
  }

  protected override void beforeSave(TenantId t, ref Document e, bool creating, const string[] changed, const Caller caller) {
    folderIn(t, e.repositoryId, e.folderId);
    auto siblings = repos.documents.findByReference(t, "repositoryId", e.repositoryId.value)
      .filter!(o => o.folderId == e.folderId).array;
    requireUniqueName(siblings, e, term);
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.documents, repos.documents.countAll(t)))
      throw DmsException.ruleViolation("rule.quotaDocuments", t.value, quota.documents.to!string);
  }

  override void remove(TenantId t, DocumentId id, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    writableRepository(t, e.repositoryId);
    if (e.isCheckedOut && e.checkedOutBy != caller.user && !caller.has(adminScope))
      throw DmsException.ruleViolation("rule.checkedOutByOther", e.name, e.checkedOutBy.value);
    Json data = nameData(e);
    batch(() {
      data["versions"] = repos.versions.removeByReference(t, "documentId", id.value);
      data["permissions"] = repos.permissions.removeByReference(t, "documentId", id.value);
      size_t removed;
      foreach (f; files.list(t))
        if (f.documentId == id.value && files.remove(t, f.id))
          removed++;
      data["files"] = removed;
      repos.documents.removeById(t, id);
    });
    emit("document.deleted", t, caller.user, id.value, data);
  }

  // ── versioning ──────────────────────────────────────────────────────────

  Document checkOut(TenantId t, DocumentId id, const Caller caller) {
    auto d = get(t, id, caller);
    authorizeWrite(t, d, caller);
    if (d.isCheckedOut)
      throw DmsException.ruleViolation("rule.alreadyCheckedOut", d.name);
    d.checkedOutBy = caller.user;
    d.checkedOutAt = now;
    stampUpdated(d, caller.user, d.checkedOutAt);
    repos.documents.save(d);
    emit("document.checkedOut", t, caller.user, id.value, nameData(d));
    return d;
  }

  Document cancelCheckOut(TenantId t, DocumentId id, const Caller caller) {
    caller.require(editScope);
    auto d = get(t, id, caller);
    if (!d.isCheckedOut)
      throw DmsException.ruleViolation("rule.notCheckedOut", d.name);
    if (d.checkedOutBy != caller.user && !caller.has(manageScope))
      throw DmsException.ruleViolation("rule.checkedOutByOther", d.name, d.checkedOutBy.value);
    // the working copy goes: back to the content of the last version
    auto last = latestVersion(t, d.id);
    if (!last.isNull && last.contentFileId != d.contentFileId) {
      dropUnreferenced(t, d.contentFileId, d.id);
      d.fileName = last.fileName;
      d.mimeType = last.mimeType;
      d.sizeBytes = last.sizeBytes;
      d.checksum = last.checksum;
      d.contentFileId = last.contentFileId;
    }
    d.checkedOutBy = UserId.init;
    d.checkedOutAt = 0;
    stampUpdated(d, caller.user, now);
    repos.documents.save(d);
    emit("document.checkOutCancelled", t, caller.user, id.value, nameData(d));
    return d;
  }

  Document checkIn(TenantId t, DocumentId id, CheckInInput input, const Caller caller) {
    caller.require(editScope);
    auto d = get(t, id, caller);
    if (!d.isCheckedOut)
      throw DmsException.ruleViolation("rule.notCheckedOut", d.name);
    authorizeWrite(t, d, caller);
    requireMaxLength(input.comment, 1000, "comment");
    batch(() {
      freeze(t, d, input.major, input.comment, caller.user);
      d.checkedOutBy = UserId.init;
      d.checkedOutAt = 0;
      stampUpdated(d, caller.user, now);
      repos.documents.save(d);
    });
    emit("document.checkedIn", t, caller.user, id.value, Json([
        "name": Json(d.name), "version": Json(d.versionLabel), "major": Json(input.major)
      ]));
    return d;
  }

  /// A new version of the document as it is (the first one stays 1.0).
  private void freeze(TenantId t, ref Document d, bool major, string comment, UserId actor) {
    if (d.versionCount > 0)
      d.advanceVersion(major);
    auto v = snapshotOf(d, major || d.versionCount == 0, comment);
    stampCreated!(DocumentVersion, DocumentVersionId)(v, t, actor, newResourceId(), nextTime);
    v.validate();
    repos.versions.save(v);
    d.versionCount++;
  }

  private DocumentVersion latestVersion(TenantId t, DocumentId id) {
    auto all = repos.versions.findByReference(t, "documentId", id.value);
    return all.length ? all[$ - 1] : DocumentVersion.init;
  }

  /// Remove a content file no version of the document refers to.
  private void dropUnreferenced(TenantId t, StoredFileId file, DocumentId document) {
    if (file.isNull)
      return;
    foreach (v; repos.versions.findByReference(t, "documentId", document.value))
      if (v.contentFileId == file)
        return;
    files.remove(t, file);
  }

  // ── content ─────────────────────────────────────────────────────────────

  Document setContent(TenantId t, DocumentId id, ContentInput input, const Caller caller) @trusted {
    import std.digest.sha : sha256Of;
    import std.digest : toHexString, LetterCase;

    auto d = get(t, id, caller);
    authorizeWrite(t, d, caller);
    auto name = baseFileName(input.fileName.length ? input.fileName : d.fileName.length ? d.fileName : d.name);
    if (input.content.length == 0)
      throw DmsException.invalid("error.fileEmpty");
    if (input.content.length > maxBytes)
      throw DmsException.invalid("error.fileTooLarge", input.content.length.to!string, maxBytes.to!string);
    auto repository = writableRepository(t, d.repositoryId);
    auto mime = mimeTypeOf(name);
    if (!repository.allows(mime))
      throw DmsException.ruleViolation("rule.mimeTypeNotAllowed", repository.name, mime);
    if (repository.capacityLimitBytes > 0
      && repositoryUsage(repos, t, repository.id) + cast(long) input.content.length > repository.capacityLimitBytes)
      throw DmsException.ruleViolation("rule.capacityExceeded", repository.name, repository.capacityLimitBytes.to!string);

    StoredFile f;
    f.tenantId = t;
    f.id = StoredFileId(newResourceId());
    f.name = name;
    f.folder = "documents/" ~ d.id.value;
    f.documentId = d.id.value;
    f.description = d.name;
    f.validate();
    f.mimeType = mime;
    f.sizeBytes = cast(long) input.content.length;
    f.sha256 = toHexString!(LetterCase.lower)(sha256Of(input.content)).idup;
    f.uploadedBy = caller.user.value;
    f.uploadedAt = now;
    auto previous = d.contentFileId;
    batch(() {
      files.put(f, input.content);
      d.fileName = f.name;
      d.mimeType = f.mimeType;
      d.sizeBytes = f.sizeBytes;
      d.checksum = f.sha256;
      d.contentFileId = f.id;
      if (d.isCheckedOut)
        dropUnreferenced(t, previous, d.id); // the working copy
      else if (repository.versioningEnabled)
        freeze(t, d, false, "", caller.user);
      else
        dropUnreferenced(t, previous, d.id);
      stampUpdated(d, caller.user, now);
      repos.documents.save(d);
    });
    emit("document.contentUpdated", t, caller.user, id.value, Json([
        "name": Json(d.name), "file": Json(f.name), "size": Json(f.sizeBytes), "version": Json(d.versionLabel),
        "channel": Json(input.channel)
      ]));
    return d;
  }

  ContentResult content(TenantId t, DocumentId id, const Caller caller) {
    caller.require(readScope);
    auto d = get(t, id, caller);
    if (!d.hasContent)
      throw DmsException.notFound("file", d.name);
    return readContent(t, d.contentFileId, d.fileName, d.mimeType, id.value, d.versionLabel, caller);
  }

  private ContentResult readContent(TenantId t, StoredFileId file, string fileName, string mimeType, string subject,
    string versionLabel, const Caller caller) {
    auto bytes = files.read(t, file);
    if (bytes is null)
      throw DmsException.notFound("file", fileName);
    emit("content.downloaded", t, caller.user, subject, Json([
        "file": Json(fileName), "version": Json(versionLabel)
      ]));
    return ContentResult(fileName, mimeType, bytes);
  }

  // ── lifecycle ───────────────────────────────────────────────────────────

  Document transition(TenantId t, DocumentId id, DocumentAction action, const Caller caller) {
    caller.require(scopeOf(action));
    auto d = get(t, id, caller);
    writableRepository(t, d.repositoryId);
    if (!mayAccessDocument(repos, t, d, caller, PermissionLevel.write, now))
      throw DmsException.forbidden("rule.accessDenied", d.name);
    if (d.isCheckedOut)
      throw DmsException.ruleViolation("rule.checkedOutStatus", d.name);
    d.status = nextDocumentStatus(d.status, action, d.name);
    if (action == DocumentAction.activate && !d.hasContent)
      throw DmsException.ruleViolation("error.noContent", d.name);
    stampUpdated(d, caller.user, now);
    repos.documents.save(d);
    auto event = action == DocumentAction.activate ? "activated" : action == DocumentAction.obsolete ? "obsoleted"
      : action == DocumentAction.archive ? "archived" : "restored";
    emit("document." ~ event, t, caller.user, id.value, Json([
        "name": Json(d.name), "version": Json(d.versionLabel)
      ]));
    return d;
  }

  /// Housekeeping: an active document past validTo becomes obsolete.
  package bool expire(TenantId t, ref Document d, UserId actor) {
    if (d.status != DocumentStatus.active || d.isCheckedOut || !d.isExpiredAt(now))
      return false;
    d.status = DocumentStatus.obsolete;
    stampUpdated(d, actor, now);
    repos.documents.save(d);
    emit("document.expired", t, actor, d.id.value, Json(["name": Json(d.name), "validTo": Json(d.validTo)]));
    return true;
  }

  // ── versions and queries ────────────────────────────────────────────────

  DocumentVersion[] versions(TenantId t, DocumentId id, const Caller caller) {
    caller.require(readScope);
    get(t, id, caller);
    auto all = repos.versions.findByReference(t, "documentId", id.value);
    all.sort!((a, b) => versionRank(a.versionLabel) > versionRank(b.versionLabel));
    return all;
  }

  DocumentVersion version_(TenantId t, DocumentVersionId id, const Caller caller) {
    caller.require(readScope);
    auto v = repos.versions.findById(t, id);
    if (v.isNull)
      throw DmsException.notFound("documentVersion", id.value);
    auto d = repos.documents.findById(t, v.documentId);
    if (d.isNull || !visible(d, caller))
      throw DmsException.notFound("documentVersion", id.value);
    return v;
  }

  DocumentVersion[] allVersions(TenantId t, const Caller caller) {
    caller.require(readScope);
    bool[string] open;
    foreach (d; list(t, caller))
      open[d.id.value] = true;
    auto all = repos.versions.findAll(t).filter!(v => (v.documentId.value in open) !is null).array;
    // newest first per document (the order of the storage is not the order of the versions)
    all.sort!((a, b) => a.documentId.value != b.documentId.value ? a.documentId.value < b.documentId.value
        : versionRank(a.versionLabel) > versionRank(b.versionLabel));
    return all;
  }

  ContentResult versionContent(TenantId t, DocumentVersionId id, const Caller caller) {
    auto v = version_(t, id, caller);
    if (v.contentFileId.isNull)
      throw DmsException.notFound("file", v.name);
    return readContent(t, v.contentFileId, v.fileName, v.mimeType, v.documentId.value, v.versionLabel, caller);
  }

  Document[] inFolder(TenantId t, RepositoryId repository, FolderId folder, const Caller caller) {
    caller.require(readScope);
    return repos.documents.findByReference(t, "repositoryId", repository.value)
      .filter!(d => d.folderId == folder && visible(d, caller)).array;
  }

  long[DocumentStatus] countByStatus(TenantId t, const Caller caller) {
    long[DocumentStatus] counts;
    foreach (d; list(t, caller))
      counts[d.status]++;
    return counts;
  }
}

// ── permissions ─────────────────────────────────────────────────────────────

class ManagePermissionsUseCase : ContentInteractor!(Permission, PermissionId, PermissionInput), IManagePermissions {
  this(DmsRepositories repos, IClock clock, IAuditTrail audit, IDmsUnitOfWork unitOfWork, DmsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDmsRepository!(Permission, PermissionId) store() {
    return repos.permissions;
  }

  protected override string term() {
    return "permission";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// An entry stays on its target; grant a new one instead.
  protected override string[] immutableAttributes() {
    return ["repositoryId", "folderId", "documentId"];
  }

  protected override void fromInput(TenantId t, ref Permission e, PermissionInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    if (e.principalType == PrincipalType.everyone)
      e.principalId = "";
  }

  protected override void check(TenantId t, const Permission e) {
    e.validate();
    auto repository = required(repos.repositories.findById(t, e.repositoryId), "repository", e.repositoryId.value);
    if (!e.folderId.isNull) {
      auto f = required(repos.folders.findById(t, e.folderId), "folder", e.folderId.value);
      if (f.repositoryId != e.repositoryId)
        throw DmsException.ruleViolation("rule.permissionTarget", "@term.folder", f.name, repository.name);
    }
    if (!e.documentId.isNull) {
      auto d = required(repos.documents.findById(t, e.documentId), "document", e.documentId.value);
      if (d.repositoryId != e.repositoryId)
        throw DmsException.ruleViolation("rule.permissionTarget", "@term.document", d.name, repository.name);
    }
  }

  protected override void beforeSave(TenantId t, ref Permission e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.permissions.findByReference(t, "repositoryId", e.repositoryId.value))
      if (o.id != e.id && o.targetKind == e.targetKind && o.targetId == e.targetId
        && o.principalType == e.principalType && o.principalId == e.principalId)
        throw DmsException.conflict("rule.permissionExists", e.principalId.length ? e.principalId : "*",
          "@term." ~ e.targetKind);
  }

  protected override Json beforeRemove(TenantId t, const Permission e, const Caller caller) {
    return Json(["principal": Json(e.principalId), "target": Json(e.targetKind ~ ":" ~ e.targetId)]);
  }

  /// Housekeeping: entries past validTo are removed.
  package size_t removeExpired(TenantId t, UserId actor) {
    size_t n;
    auto at = now;
    foreach (p; repos.permissions.findAll(t))
      if (p.isExpiredAt(at) && repos.permissions.removeById(t, p.id)) {
        n++;
        emit("permission.expired", t, actor, p.id.value, beforeRemove(t, p, Caller.system));
      }
    return n;
  }

  Permission[] ofTarget(TenantId t, string kind, string id, const Caller caller) {
    caller.require(readScope);
    return repos.permissions.findAll(t).filter!(p => p.targetKind == kind && p.targetId == id).array;
  }
}
