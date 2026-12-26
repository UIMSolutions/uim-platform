/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage of a tenant: upload, download, rename / move and delete.
/// Size limit per file, quota per tenant, one file per path; type and
/// checksum are computed by the service.
module uim.platform.service_manager.application.usecases.files;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : ResourceInteractor!(StoredFile, StoredFileId, FileInput), IManageFiles {
  protected IFileStorage storage;

  this(ServiceManagerRepositories repos, IClock clock, IAuditTrail audit, IServiceManagerUnitOfWork unitOfWork, ServiceManagerPolicy policy,
    IFileStorage storage) {
    super(repos, clock, audit, unitOfWork, policy);
    this.storage = storage;
  }

  protected override IEntityRepository!(StoredFile, StoredFileId) store() {
    return repos.files;
  }

  protected override string term() {
    return "file";
  }

  protected override string eventPrefix() {
    return "file";
  }

  protected override string requiredScope() {
    return writeScope;
  }

  protected override FileInput toInput(const StoredFile e) {
    return FileInput(e.name, e.folder, e.description, e.instanceId.value);
  }

  protected override void fromInput(TenantId t, ref StoredFile e, FileInput i, bool creating, const Caller caller) {
    auto moved = e.instanceId.value != i.instanceId.strip;
    e.name = i.name.strip;
    e.folder = normalizeFolder(i.folder);
    e.description = i.description.strip;
    e.instanceId = ServiceInstanceId(i.instanceId.strip);
    e.mimeType = mimeTypeOf(e.name);
    // the instance may be gone later; the file stays
    if (moved && !e.instanceId.isNull && !repos.instances.existsById(t, e.instanceId))
      throw ServiceManagerException.notFound("instance", e.instanceId.value);
  }

  protected override void beforeSave(TenantId t, ref StoredFile e, bool creating, const string[] changed, const Caller caller) {
    if (repos.files.findAll(t).any!(f => f.id != e.id && f.path == e.path))
      throw ServiceManagerException.exists("file", e.path);
  }

  override StoredFile create(CreateCommand!FileInput c) {
    throw ServiceManagerException.ruleViolation("rule.fileUploadOnly");
  }

  StoredFile upload(FileUpload u) {
    u.caller.require(requiredScope);
    if (u.content.length == 0)
      throw ServiceManagerException.invalid("error.fileEmpty");
    if (u.content.length > policy.maxFileBytes)
      throw ServiceManagerException.invalid("error.fileTooLarge", policy.maxFileBytes.to!string);

    StoredFile f;
    stampCreated!(StoredFile, StoredFileId)(f, u.tenantId, u.caller.user, newResourceId(), nextTime);
    auto input = u.input;
    input.name = baseFileName(input.name);
    fromInput(u.tenantId, f, input, true, u.caller);
    f.sizeBytes = u.content.length;
    f.sha256 = sha256Hex(u.content);
    check(u.tenantId, f);
    beforeSave(u.tenantId, f, true, null, u.caller);
    auto used = usageOf(u.tenantId);
    if (used.limitBytes > 0 && used.bytes + f.sizeBytes > used.limitBytes)
      throw ServiceManagerException.ruleViolation("rule.fileQuota", u.tenantId.value, used.bytes.to!string, used.limitBytes.to!string);

    storage.put(f.tenantId, f.id, u.content);
    scope (failure)
      storage.remove(f.tenantId, f.id);
    repos.files.save(f);
    emit("file.created", f.tenantId, u.caller.user, f.id.value, Json(["name": Json(f.path), "bytes": Json(f.sizeBytes)]));
    return f;
  }

  immutable(ubyte)[] content(TenantId t, StoredFileId id, const Caller caller) {
    auto f = get(t, id, caller);
    auto bytes = storage.read(t, f.id);
    if (bytes is null)
      throw ServiceManagerException.notFound("file", id.value);
    return bytes;
  }

  override StoredFile get(TenantId t, StoredFileId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override StoredFile[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  override void remove(TenantId t, StoredFileId id, const Caller caller) {
    super.remove(t, id, caller);
    storage.remove(t, id);
  }

  FileUsage usage(TenantId t, const Caller caller) {
    caller.require(readScope);
    return usageOf(t);
  }

  protected FileUsage usageOf(TenantId t) {
    auto files = repos.files.findAll(t);
    return FileUsage(files.length, files.map!(f => f.sizeBytes).sum(0L), policy.fileQuotaBytes);
  }

  long maxFileBytes() {
    return policy.maxFileBytes;
  }

  protected static string sha256Hex(const(ubyte)[] content) {
    import std.digest : LetterCase, toHexString;
    import std.digest.sha : sha256Of;

    return toHexString!(LetterCase.lower)(sha256Of(content)).idup;
  }
}

///
unittest {
  ServiceManagerPolicy policy;
  policy.maxFileBytes = 10;
  policy.fileQuotaBytes = 15;
  auto storage = new MemoryFileStorage;
  auto uc = new ManageFilesUseCase(createRepositories(new MemoryDocumentStore), new SystemClock, null, null, policy, storage);
  auto t = TenantId("t1"), other = TenantId("t2");
  auto dev = Caller.withScopes("dev", [readScope, writeScope]);
  auto viewer = Caller.withScopes("vic", [readScope]);
  auto upload(string name, size_t size, Caller by = dev) {
    return uc.upload(FileUpload(t, by, FileInput(name, "/docs/"), new ubyte[size]));
  }

  bool fails(ServiceManagerErrorKind kind, string name, size_t size, Caller by = dev) {
    return failsWith(kind, () { upload(name, size, by); });
  }

  auto f = uc.upload(FileUpload(t, dev, FileInput("C:\\x\\hello.txt", "/docs/"), cast(const(ubyte)[]) "hello"));
  assert(f.path == "docs/hello.txt" && f.sizeBytes == 5 && f.mimeType.startsWith("text/plain"));
  assert(f.sha256 == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");
  assert(uc.content(t, f.id, viewer) == "hello");
  assert(failsWith(ServiceManagerErrorKind.notFound, () { uc.content(other, f.id, viewer); }), "isolated tenants");

  with (ServiceManagerErrorKind) {
    assert(fails(forbidden, "a.bin", 1, viewer));
    assert(fails(conflict, "hello.txt", 1));
    assert(fails(invalid, "big.bin", 11) && fails(invalid, "empty.bin", 0) && fails(invalid, "..", 1));
    upload("full.bin", 10);
    assert(fails(ruleViolation, "more.bin", 1), "quota");
    assert(uc.usage(t, viewer) == FileUsage(2, 15, 15) && uc.usage(other, viewer).files == 0);

    auto renamed = uc.update(updateCommand(t, dev, f.id.value, FileInput("hello.json"), "name"));
    assert(renamed.path == "docs/hello.json" && renamed.mimeType == "application/json" && renamed.sha256 == f.sha256);
    assert(failsWith(invalid, () { uc.update(updateCommand(t, dev, f.id.value, FileInput("", "../etc"), "folder")); }));
    assert(failsWith(notFound, () { uc.update(updateCommand(t, dev, f.id.value, FileInput("", "", "", "nope"), "instanceId")); }));
    assert(failsWith(forbidden, () { uc.remove(t, f.id, viewer); }) && storage.read(t, f.id) !is null);
    assert(failsWith(ruleViolation, () { uc.create(createCommand(t, dev, "", FileInput("x"))); }));
  }
  uc.remove(t, f.id, dev);
  assert(storage.read(t, f.id) is null && uc.usage(t, viewer).files == 1);
}
