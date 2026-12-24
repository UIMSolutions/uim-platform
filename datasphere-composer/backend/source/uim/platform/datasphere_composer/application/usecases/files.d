/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage: files (imports, mapping sheets, documentation, exports)
/// of a tenant with their metadata in the document store and their content
/// in the file content storage. Read lists and downloads; Configure
/// uploads, renames, moves and deletes. Every change is audited.
module uim.platform.datasphere_composer.application.usecases.files;

import std.digest.sha : sha256Of;
import std.digest : toHexString, LetterCase;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// SHA-256 of the content, lowercase hex.
string contentChecksum(const(ubyte)[] content) @trusted {
  auto digest = sha256Of(content);
  return toHexString!(LetterCase.lower)(digest).idup;
}

class ManageFilesUseCase : ComposerInteractor, IManageFiles {
  protected IFileContentStorage contents;

  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy,
    IFileContentStorage contents) {
    super(repos, clock, audit, unitOfWork, policy);
    this.contents = contents;
  }

  StoredFile upload(UploadFileRequest r) {
    r.caller.require(configureScope);
    auto name = baseFileName(r.name);
    requireFileName(name);
    if (r.content.length == 0)
      throw ComposerException.invalid("error.fileEmpty");
    if (policy.maxFileBytes > 0 && r.content.length > policy.maxFileBytes)
      throw ComposerException.invalid("error.tooLarge", "@term.file", policy.maxFileBytes.to!string);
    if (policy.fileQuotaBytes > 0) {
      auto used = repos.files.usage(r.tenantId)[1];
      if (used + cast(long) r.content.length > policy.fileQuotaBytes)
        throw ComposerException.ruleViolation("rule.quotaFiles", r.tenantId.value, formatFileSize(policy.fileQuotaBytes));
    }
    auto id = idOrNew(r.id, "id");
    if (repos.files.existsById(r.tenantId, StoredFileId(id)))
      throw ComposerException.exists("file", id);

    StoredFile f;
    stampCreated!(StoredFile, StoredFileId)(f, r.tenantId, r.caller.user, id, nextTime);
    f.name = name;
    f.folder = normalizeFolder(r.folder);
    f.description = r.description.strip;
    f.contentType = r.contentType.strip.length ? r.contentType.strip : contentTypeFor(name);
    f.size = cast(long) r.content.length;
    f.checksum = contentChecksum(r.content);
    f.storageKey = id;
    f.validate();

    // content first: metadata never points to missing content
    contents.put(r.tenantId, f.storageKey, r.content);
    try
      repos.files.save(f);
    catch (Exception e) {
      contents.remove(r.tenantId, f.storageKey);
      throw e;
    }
    emit("file.created", r.tenantId, r.caller.user, id, auditData(f));
    return f;
  }

  FileDownload download(TenantId t, StoredFileId id, const Caller caller) {
    auto f = get(t, id, caller);
    auto content = contents.get(t, f.storageKey);
    if (content is null || content.length != f.size || contentChecksum(content) != f.checksum)
      throw ComposerException.ruleViolation("error.fileDamaged", f.name);
    return FileDownload(f, content);
  }

  StoredFile get(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(readScope);
    return repos.files.findById(t, id).required("file", id.value);
  }

  StoredFile[] list(TenantId t, const Caller caller, string folder = "", string query = "") @trusted {
    import std.uni : toLower;

    caller.require(readScope);
    auto dir = normalizeFolder(folder);
    auto q = query.strip.toLower;
    auto files = repos.files.findAll(t)
      .filter!(f => dir.length == 0 || f.folder == dir || f.folder.startsWith(dir ~ "/"))
      .filter!(f => q.length == 0 || f.name.toLower.canFind(q) || f.description.toLower.canFind(q))
      .array;
    files.reverse(); // newest first
    return files;
  }

  string[] folders(TenantId t, const Caller caller) {
    caller.require(readScope);
    bool[string] seen;
    foreach (f; repos.files.findAll(t))
      if (f.folder.length) {
        // parents too: "a/b" lists "a" and "a/b"
        auto parts = f.folder.split("/");
        foreach (i; 1 .. parts.length + 1)
          seen[parts[0 .. i].join("/")] = true;
      }
    return seen.keys.sort.array;
  }

  StoredFile update(UpdateFileRequest r) {
    r.caller.require(configureScope);
    auto f = repos.files.findById(r.tenantId, StoredFileId(r.id)).required("file", r.id);
    string[] changed;
    if (r.name.isSet && r.name.value.strip != f.name) {
      f.name = r.name.value.strip;
      changed ~= "name";
    }
    if (r.folder.isSet && normalizeFolder(r.folder.value) != f.folder) {
      f.folder = normalizeFolder(r.folder.value);
      changed ~= "folder";
    }
    if (r.description.isSet && r.description.value.strip != f.description) {
      f.description = r.description.value.strip;
      changed ~= "description";
    }
    if (changed.length == 0)
      return f;
    f.validate();
    stampUpdated(f, r.caller.user, now);
    repos.files.save(f);
    auto data = auditData(f);
    data["fields"] = changed.join(",");
    emit("file.updated", r.tenantId, r.caller.user, f.id.value, data);
    return f;
  }

  void remove(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(configureScope);
    auto f = repos.files.findById(t, id).required("file", id.value);
    repos.files.removeById(t, id);
    contents.remove(t, f.storageKey);
    emit("file.deleted", t, caller.user, id.value, auditData(f));
  }

  FileUsage usage(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto u = repos.files.usage(t);
    return FileUsage(u[0], u[1], policy.maxFileBytes, policy.fileQuotaBytes);
  }

  protected static Json auditData(const StoredFile f) {
    return Json(["name": Json(f.name), "folder": Json(f.folder), "size": Json(f.size), "checksum": Json(f.checksum)]);
  }
}
