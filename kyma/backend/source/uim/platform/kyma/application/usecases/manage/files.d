/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Interactor: file storage of a tenant. Uploads have a size limit and a quota
/// per tenant; checksum and type are computed here; a path exists only once.
module uim.platform.kyma.application.usecases.manage.files;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : IManageFilesUseCase {
  protected KymaRepositories repos;
  protected IKymaEventPublisher publisher;
  protected FileLimits limits;

  this(KymaRepositories repos, IKymaEventPublisher publisher, FileLimits limits) {
    this.repos = repos;
    this.publisher = publisher;
    this.limits = limits;
  }

  StoredFile[] list(KymaCaller caller) {
    caller.require(viewerScope);
    return repos.files.findByTenant(caller.tenantId).sort!((a, b) => a.path < b.path).array;
  }

  StoredFile get(KymaCaller caller, StoredFileId id) {
    caller.require(viewerScope);
    auto file = id.isNull ? StoredFile.init : repos.files.findById(caller.tenantId, id);
    if (file.isNull)
      throw new KymaNotFoundException("File '" ~ idText(id) ~ "' not found");
    return file;
  }

  immutable(ubyte)[] content(KymaCaller caller, StoredFileId id) {
    auto bytes = repos.fileContents.read(caller.tenantId, get(caller, id).id);
    if (bytes is null)
      throw new KymaNotFoundException("The content of file '" ~ idText(id) ~ "' is missing");
    return bytes;
  }

  StoredFile upload(KymaCaller caller, FileSpec spec, const(ubyte)[] content) {
    caller.require(developerScope);
    validate(content.length > 0, "The file is empty");
    if (content.length > limits.maxFileBytes)
      throw new KymaException("The file is larger than " ~ limits.maxFileBytes.to!string ~ " bytes", 413)
        .withCode("FileTooLarge");
    if (limits.quotaBytes > 0 && usage(caller).bytes + cast(long) content.length > limits.quotaBytes)
      throw new KymaConflictException("The file storage of the tenant is full").withCode("StorageFull");

    auto file = StoredFile(caller.tenantId);
    file.createdBy = caller.userId;
    file.updatedBy = caller.userId;
    spec.name = baseFileName(spec.name);
    apply(file, spec);
    file.sizeBytes = content.length;
    file.sha256 = sha256Hex(content);
    repos.fileContents.put(file.tenantId, file.id, content);
    scope (failure)
      repos.fileContents.remove(file.tenantId, file.id);
    repos.files.save(file);
    publish("kyma.file.stored", caller, file);
    return file;
  }

  StoredFile update(KymaCaller caller, StoredFileId id, FileSpec spec) {
    caller.require(developerScope);
    auto file = get(caller, id);
    apply(file, spec);
    file.update(caller.userId);
    repos.files.update(file);
    return file;
  }

  void remove(KymaCaller caller, StoredFileId id) {
    caller.require(developerScope);
    auto file = get(caller, id);
    repos.files.remove(file);
    repos.fileContents.remove(file.tenantId, file.id);
    publish("kyma.file.removed", caller, file);
  }

  FileUsage usage(KymaCaller caller) {
    caller.require(viewerScope);
    auto files = repos.files.findByTenant(caller.tenantId);
    return FileUsage(files.length, files.map!(f => f.sizeBytes).sum(0L), limits.quotaBytes);
  }

  long maxFileBytes() {
    return limits.maxFileBytes;
  }

  protected void apply(ref StoredFile file, FileSpec spec) {
    auto name = spec.name.strip, folder = normalizeFolder(spec.folder);
    auto problem = filePathProblem(name, folder);
    validate(problem.length == 0, "Invalid path: " ~ problem);
    validate(spec.description.length <= 1000, "The description is too long");
    file.name = name;
    file.folder = folder;
    file.description = spec.description.strip;
    file.mimeType = mimeTypeOf(name);
    ensureState(!repos.files.findByTenant(file.tenantId).any!(f => f.id != file.id && f.path == file.path),
      "File '" ~ file.path ~ "' already exists");
  }

  protected void publish(string topic, KymaCaller caller, StoredFile file) {
    publisher.publish(topic, Json.emptyObject
        .set("tenantId", idText(caller.tenantId))
        .set("actor", idText(caller.userId))
        .set("id", idText(file.id))
        .set("name", file.path));
  }

  protected static string sha256Hex(const(ubyte)[] content) {
    import std.digest : LetterCase, toHexString;
    import std.digest.sha : sha256Of;

    return toHexString!(LetterCase.lower)(sha256Of(content)).idup;
  }
}
