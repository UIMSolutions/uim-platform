/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage of a tenant: upload, list, download, rename / move and
/// delete files. Metadata goes to the StoredFile repository, the bytes to
/// the file content store under the id of the file.
///
/// Rights: Read lists and downloads, Process uploads and changes or deletes the
/// own files, Manage changes and deletes every file. Limits: maxFileBytes per
/// file and maxTenantFileBytes per tenant (policy).
module uim.platform.situation_automation.application.usecases.files;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : SituationAutomationInteractor, IManageFiles {
  protected IFileContentStore contents;

  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork,
    SituationAutomationPolicy policy, IFileContentStore contents) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "ManageFilesUseCase needs a file content store");
    this.contents = contents;
  }

  StoredFile upload(UploadFileRequest r) {
    r.caller.require(processScope);
    if (r.content.length == 0)
      throw SituationAutomationException.invalid("error.fileEmpty");
    auto size = cast(long) r.content.length;
    if (policy.maxFileBytes > 0 && size > policy.maxFileBytes)
      throw SituationAutomationException.ruleViolation("rule.fileTooLarge", size.to!string, policy.maxFileBytes.to!string);
    if (policy.maxTenantFileBytes > 0 && repos.files.totalBytes(r.tenantId) + size > policy.maxTenantFileBytes)
      throw SituationAutomationException.ruleViolation("rule.quotaFileBytes", r.tenantId.value, policy.maxTenantFileBytes.to!string);

    StoredFile f;
    stampCreated!(StoredFile, StoredFileId)(f, r.tenantId, r.caller.user, newResourceId(), nextTime);
    f.name = baseFileName(r.name);
    f.folder = normalizeFolder(r.folder);
    f.description = r.description.strip;
    f.contentType = r.contentType.strip.length && r.contentType.strip != "application/octet-stream"
      ? r.contentType.strip : contentTypeOf(f.name);
    f.labels = cleanList(r.labels);
    f.size = size;
    f.sha256 = sha256Hex(r.content);
    f.validate();

    // content first: metadata never points to missing bytes
    contents.write(r.tenantId, f.id.value, r.content);
    try
      repos.files.save(f);
    catch (Exception e) {
      contents.remove(r.tenantId, f.id.value);
      throw e;
    }
    emit("file.uploaded", r.tenantId, r.caller.user, f.id.value, auditData(f));
    return f;
  }

  StoredFile update(UpdateFileRequest r) {
    auto f = get(r.tenantId, StoredFileId(r.id), r.caller);
    authorizeWrite(f, r.caller);
    string[] fields;
    if (r.name.isSet && r.name.value.strip != f.name) {
      f.name = r.name.value.strip;
      fields ~= "name";
    }
    if (r.folder.isSet && normalizeFolder(r.folder.value) != f.folder) {
      f.folder = normalizeFolder(r.folder.value);
      fields ~= "folder";
    }
    if (r.description.isSet && r.description.value.strip != f.description) {
      f.description = r.description.value.strip;
      fields ~= "description";
    }
    if (r.labels.isSet && cleanList(r.labels.value) != f.labels) {
      f.labels = cleanList(r.labels.value);
      fields ~= "labels";
    }
    if (fields.length == 0)
      return f;
    f.validate();
    stampUpdated(f, r.caller.user, now);
    repos.files.save(f);
    auto data = auditData(f);
    data["fields"] = fields.join(",");
    emit("file.updated", r.tenantId, r.caller.user, f.id.value, data);
    return f;
  }

  StoredFile get(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.files.findById(t, id), "file", id.value);
  }

  StoredFile[] list(TenantId t, const Caller caller, string folder = "") {
    caller.require(readScope);
    auto all = repos.files.findAll(t);
    auto f = normalizeFolder(folder);
    if (f.length == 0)
      return all;
    return all.filter!(x => x.folder == f || x.folder.startsWith(f ~ "/")).array;
  }

  FileDownload download(TenantId t, StoredFileId id, const Caller caller) {
    FileDownload d;
    d.file = get(t, id, caller);
    d.content = contents.read(t, id.value);
    if (d.content is null)
      throw SituationAutomationException.notFound("file", id.value);
    return d;
  }

  void remove(TenantId t, StoredFileId id, const Caller caller) {
    auto f = get(t, id, caller);
    authorizeWrite(f, caller);
    repos.files.removeById(t, id);
    contents.remove(t, id.value);
    emit("file.deleted", t, caller.user, id.value, auditData(f));
  }

  FileUsage usage(TenantId t, const Caller caller) {
    caller.require(readScope);
    FileUsage u;
    bool[string] folders;
    foreach (f; repos.files.findAll(t)) {
      u.files++;
      u.bytes += f.size;
      if (f.folder.length)
        folders[f.folder] = true;
    }
    u.folders = folders.keys.sort.array;
    u.maxFileBytes = policy.maxFileBytes;
    u.maxTenantBytes = policy.maxTenantFileBytes;
    return u;
  }

  /// Process for the own files, Manage for every file.
  protected void authorizeWrite(const StoredFile f, const Caller caller) {
    if (caller.has(manageScope))
      return;
    caller.require(processScope);
    if (!f.isOwnedBy(caller.user))
      throw SituationAutomationException.forbidden("rule.fileOwner", f.name);
  }

  protected static Json auditData(const StoredFile f) {
    return Json(["name": Json(f.path), "size": Json(f.size), "contentType": Json(f.contentType)]);
  }
}
