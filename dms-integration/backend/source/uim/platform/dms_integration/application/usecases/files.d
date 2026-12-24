/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use case of the file storage: the contents of the document versions
/// (written by the document use case) and attachments of the tenant.
/// Uploads need Write; the uploader or an administrator may delete
/// attachments, contents of documents go with their document only; every
/// change and download is audited.
module uim.platform.dms_integration.application.usecases.files;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : IManageFiles {
  protected IFileStorage storage;
  protected IManageDocuments documents;
  protected IClock clock;
  protected IAuditTrail audit;
  protected size_t maxBytes;

  this(IFileStorage storage, IManageDocuments documents, IClock clock, IAuditTrail audit,
    size_t maxBytes = maxStoredFileBytes) {
    this.storage = storage;
    this.documents = documents;
    this.clock = clock;
    this.audit = audit;
    this.maxBytes = maxBytes;
  }

  StoredFile upload(UploadFileCommand c) @trusted {
    import std.digest.sha : sha256Of;
    import std.digest : toHexString, LetterCase;

    c.caller.require(editScope);
    auto name = baseFileName(c.fileName);
    if (c.content.length == 0)
      throw DmsException.invalid("error.fileEmpty");
    if (c.content.length > maxBytes)
      throw DmsException.invalid("error.fileTooLarge", c.content.length.to!string, maxBytes.to!string);

    StoredFile f;
    f.tenantId = c.tenantId;
    f.id = StoredFileId(newResourceId());
    f.name = name;
    f.folder = normalizeFolder(c.folder);
    f.documentId = c.documentId.strip;
    f.description = c.description.strip;
    foreach (text; [f.name, f.folder, f.description])
      requireUtf8(text);
    f.validate();
    if (f.documentId.length && documents !is null)
      documents.get(c.tenantId, DocumentId(f.documentId), c.caller); // notFound if unknown

    f.mimeType = mimeTypeOf(name);
    f.sizeBytes = cast(long) c.content.length;
    f.sha256 = toHexString!(LetterCase.lower)(sha256Of(c.content)).idup;
    f.uploadedBy = c.caller.user.value;
    f.uploadedAt = clock.now();
    storage.put(f, c.content);
    audit.record("file.uploaded", c.tenantId, c.caller.user, f.id.value,
      Json(["name": Json(f.path), "size": Json(f.sizeBytes), "document": Json(f.documentId), "channel": Json(c.channel)]));
    return f;
  }

  /// Names come from query strings and multipart headers: no broken UTF-8.
  private static void requireUtf8(string text) @trusted {
    import std.utf : validate, UTFException;

    try
      validate(text);
    catch (UTFException)
      throw DmsException.invalid("error.fileEncoding");
  }

  StoredFile get(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(readScope);
    auto f = storage.find(t, id);
    if (f.isNull)
      throw DmsException.notFound("file", id.value);
    return f;
  }

  StoredFile[] list(TenantId t, const Caller caller, string folder = null, string search = null) @trusted {
    caller.require(readScope);
    auto wanted = normalizeFolder(folder);
    auto files = storage.list(t).filter!(f => (folder is null || f.folder == wanted) && f.matches(search)).array;
    files.sort!((a, b) => a.uploadedAt > b.uploadedAt);
    return files;
  }

  immutable(ubyte)[] content(TenantId t, StoredFileId id, const Caller caller) {
    auto f = get(t, id, caller);
    auto bytes = storage.read(t, f.id);
    if (bytes is null)
      throw DmsException.notFound("file", id.value);
    audit.record("file.downloaded", t, caller.user, f.id.value, Json(["name": Json(f.path)]));
    return bytes;
  }

  void remove(TenantId t, StoredFileId id, const Caller caller) {
    // administrators may delete any file; others need Write and must be the uploader
    if (!caller.has(adminScope))
      caller.require(editScope);
    auto f = get(t, id, caller);
    if (f.folder.startsWith("documents/") && f.documentId.length && documents !is null
      && !documents.get(t, DocumentId(f.documentId), Caller.system).isNull)
      throw DmsException.ruleViolation("rule.documentContent", f.name);
    if (!caller.has(adminScope) && f.uploadedBy != caller.user.value)
      throw DmsException.forbidden("rule.fileNotOwner", f.path);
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
