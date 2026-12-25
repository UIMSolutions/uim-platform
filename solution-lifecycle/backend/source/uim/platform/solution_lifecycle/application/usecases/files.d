/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use case of the file storage: MTA archive files (.mtar), descriptors and
/// documents per tenant, optionally assigned to a registered archive. An
/// .mtar assigned to an archive must have its SHA-256 checksum. Uploads
/// need Deploy; the uploader or a user with Manage may delete; every change
/// and download is audited.
module uim.platform.solution_lifecycle.application.usecases.files;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : IManageFiles {
  protected IFileStorage storage;
  protected IManageArchives archives;
  protected IClock clock;
  protected IAuditTrail audit;
  protected size_t maxBytes;

  this(IFileStorage storage, IManageArchives archives, IClock clock, IAuditTrail audit,
    size_t maxBytes = maxStoredFileBytes) {
    this.storage = storage;
    this.archives = archives;
    this.clock = clock;
    this.audit = audit;
    this.maxBytes = maxBytes;
  }

  /// Everything about an upload that can be checked without the archive.
  StoredFile check(UploadFileCommand c) @trusted {
    import std.digest.sha : sha256Of;
    import std.digest : toHexString, LetterCase;

    c.caller.require(deployScope);
    auto name = baseFileName(c.fileName);
    if (c.content.length == 0)
      throw SolutionLifecycleException.invalid("error.fileEmpty");
    if (c.content.length > maxBytes)
      throw SolutionLifecycleException.invalid("error.fileTooLarge", c.content.length.to!string, maxBytes.to!string);

    StoredFile f;
    f.tenantId = c.tenantId;
    f.id = StoredFileId(newResourceId());
    f.name = name;
    f.folder = normalizeFolder(c.folder);
    f.archiveId = c.archiveId.strip;
    f.description = c.description.strip;
    foreach (text; [f.name, f.folder, f.description])
      requireUtf8(text);
    f.validate();
    f.mimeType = mimeTypeOf(name);
    f.sizeBytes = cast(long) c.content.length;
    f.sha256 = toHexString!(LetterCase.lower)(sha256Of(c.content)).idup;
    f.uploadedBy = c.caller.user.value;
    f.uploadedAt = clock.now();
    return f;
  }

  StoredFile upload(UploadFileCommand c) {
    auto f = check(c);
    if (f.archiveId.length) {
      auto a = archives.get(c.tenantId, MtaArchiveId(f.archiveId), c.caller); // notFound if unknown
      if (isArchiveFile(f.name) && a.checksum.length == 64 && !sameName(a.checksum, f.sha256))
        throw SolutionLifecycleException.ruleViolation("rule.fileChecksum", f.name, a.mtaId ~ " " ~ a.mtaVersion);
    }
    storage.put(f, c.content);
    audit.record("file.uploaded", c.tenantId, c.caller.user, f.id.value,
      Json(["name": Json(f.path), "size": Json(f.sizeBytes), "archive": Json(f.archiveId), "channel": Json(c.channel)]));
    return f;
  }

  private static bool isArchiveFile(string name) {
    return name.toLower.endsWith(".mtar");
  }

  /// Names come from query strings and multipart headers: no broken UTF-8.
  private static void requireUtf8(string text) @trusted {
    import std.utf : validate, UTFException;

    try
      validate(text);
    catch (UTFException)
      throw SolutionLifecycleException.invalid("error.fileEncoding");
  }

  StoredFile get(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(readScope);
    auto f = storage.find(t, id);
    if (f.isNull)
      throw SolutionLifecycleException.notFound("file", id.value);
    return f;
  }

  StoredFile[] list(TenantId t, const Caller caller, string folder = null) @trusted {
    caller.require(readScope);
    auto wanted = normalizeFolder(folder);
    auto files = storage.list(t).filter!(f => folder is null || f.folder == wanted).array;
    files.sort!((a, b) => a.uploadedAt > b.uploadedAt);
    return files;
  }

  immutable(ubyte)[] content(TenantId t, StoredFileId id, const Caller caller) {
    auto f = get(t, id, caller);
    auto bytes = storage.read(t, f.id);
    if (bytes is null)
      throw SolutionLifecycleException.notFound("file", id.value);
    audit.record("file.downloaded", t, caller.user, f.id.value, Json(["name": Json(f.path)]));
    return bytes;
  }

  void remove(TenantId t, StoredFileId id, const Caller caller) {
    // Manage may delete any file, Deploy only the own ones
    if (!caller.has(manageScope))
      caller.require(deployScope);
    auto f = get(t, id, caller);
    if (!caller.has(manageScope) && f.uploadedBy != caller.user.value)
      throw SolutionLifecycleException.forbidden("rule.fileNotOwner", f.path);
    storage.remove(t, f.id);
    audit.record("file.deleted", t, caller.user, f.id.value, Json(["name": Json(f.path)]));
  }

  string[] folders(TenantId t, const Caller caller) @trusted {
    caller.require(readScope);
    return storage.list(t).map!(f => f.folder).filter!(f => f.length > 0).array.sort.uniq.array;
  }

  long[2] usage(TenantId t, const Caller caller) @trusted {
    caller.require(readScope);
    auto files = storage.list(t);
    return [cast(long) files.length, files.map!(f => f.sizeBytes).sum(0L)];
  }
}
