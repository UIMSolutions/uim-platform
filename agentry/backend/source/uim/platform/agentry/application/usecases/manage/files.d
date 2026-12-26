/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// File storage: uploads with size limit and tenant quota, checksum and type
/// computed by the service, one file per path.
module uim.platform.agentry.application.usecases.manage.files;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageFilesUseCase : ResourceUseCase!StoredFile, IManageFiles {
  protected IFileStorage storage;
  protected IMobileApplicationRepository applications;
  protected long maxBytes;
  protected long quotaBytes;

  /// quotaBytes 0 = unlimited
  this(IEntityRepository!StoredFile repo, IFileStorage storage, IMobileApplicationRepository applications,
    long maxBytes, long quotaBytes) {
    super(repo);
    this.storage = storage;
    this.applications = applications;
    this.maxBytes = maxBytes;
    this.quotaBytes = quotaBytes;
  }

  protected override string label() {
    return "File";
  }

  override UsecaseResult create(StoredFile draft, UserId by) {
    return rejected("Files are created by an upload");
  }

  UsecaseResult upload(FileUpload u, UserId by) {
    return guarded(() {
      if (u.content.length == 0)
        return invalid("the file is empty");
      if (u.content.length > maxBytes)
        return invalid("the file is larger than %d bytes".format(maxBytes));
      auto used = usage(u.tenantId);
      if (quotaBytes > 0 && used.bytes + cast(long) u.content.length > quotaBytes)
        throw new BusinessRuleException("The file storage of the tenant is full (%d of %d bytes used)".format(used.bytes, quotaBytes));

      auto f = newEntity!StoredFile(u.tenantId, StoredFileId.init, by);
      f.name = baseFileName(u.name);
      f.folder = u.folder;
      f.description = u.description;
      f.applicationId = u.applicationId;
      f.sizeBytes = u.content.length;
      f.sha256 = sha256Hex(u.content);
      string[] errors;
      prepare(f, StoredFile.init, by, errors);
      if (errors.length)
        return invalid(errors);
      storage.put(f.tenantId, f.id, u.content);
      scope (failure)
        storage.remove(f.tenantId, f.id);
      repo.save(f);
      return created(f.id.value, "File stored");
    });
  }

  immutable(ubyte)[] content(TenantId tenantId, string id) {
    auto f = get(tenantId, id);
    return f.isNull ? null : storage.read(tenantId, f.id);
  }

  FileUsage usage(TenantId tenantId) {
    auto files = repo.findByTenant(tenantId);
    return FileUsage(files.length, files.map!(f => f.sizeBytes).sum(0L), quotaBytes);
  }

  long maxFileBytes() {
    return maxBytes;
  }

  override UsecaseResult remove(TenantId tenantId, string id, UserId by) {
    auto result = super.remove(tenantId, id, by);
    if (result.isSuccess)
      storage.remove(tenantId, StoredFileId(id));
    return result;
  }

  protected override void prepare(ref StoredFile next, const StoredFile previous, UserId by, ref string[] errors) {
    next.name = next.name.strip;
    next.folder = normalizeFolder(next.folder);
    auto problem = filePathProblem(next.name, next.folder);
    if (problem.length)
      errors ~= problem;
    if (next.description.length > 1000)
      errors ~= "description is too long";
    if (errors.length)
      return;
    if (!next.applicationId.isNull && !applications.existsById(next.tenantId, next.applicationId))
      throw new BusinessRuleException("Mobile application '" ~ next.applicationId.value ~ "' does not exist");
    ensureUnique(repo.findByTenant(next.tenantId).any!(e => e.id != next.id && e.path == next.path),
      "File '" ~ next.path ~ "' already exists");
    next.mimeType = mimeTypeOf(next.name);
  }

  protected static string sha256Hex(const(ubyte)[] content) {
    import std.digest : LetterCase, toHexString;
    import std.digest.sha : sha256Of;

    return toHexString!(LetterCase.lower)(sha256Of(content)).idup;
  }
}

///
unittest {
  mixin(ShowTest!("ManageFilesUseCase"));

  auto t = TenantId("t1");
  auto by = UserId("ada");
  auto storage = new MemoryFileStorage;
  auto uc = new ManageFilesUseCase(new EntityRepository!StoredFile(), storage, new MobileApplicationRepository(), 10, 15);
  FileUpload u;
  u.tenantId = t;
  u.name = "C:\\docs\\hello.txt";
  u.folder = "/docs/";
  u.content = cast(const(ubyte)[]) "hello";
  auto r = uc.upload(u, by);
  assert(r.isSuccess, r.message);
  auto f = uc.get(t, r.id);
  assert(f.path == "docs/hello.txt" && f.sizeBytes == 5 && f.mimeType.startsWith("text/plain"));
  assert(f.sha256 == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");
  assert(uc.content(t, r.id) == "hello" && uc.content(TenantId("t2"), r.id) is null);

  assert(uc.upload(u, by).code == 422); // same path
  u.name = "big.bin";
  u.content = new ubyte[11];
  assert(uc.upload(u, by).code == 400);
  u.content = new ubyte[10];
  assert(uc.upload(u, by).isSuccess);
  u.name = "more.bin";
  u.content = new ubyte[1];
  assert(uc.upload(u, by).code == 422); // quota
  assert(uc.usage(t) == FileUsage(2, 15, 15) && uc.usage(TenantId("t2")).files == 0);

  f.name = "hello.json";
  assert(uc.update(f, by).isSuccess && uc.get(t, r.id).mimeType == "application/json");
  f.folder = "../etc";
  assert(uc.update(f, by).code == 400);
  assert(uc.create(f, by).code == 422);
  assert(uc.remove(t, r.id, by).isSuccess && storage.read(t, StoredFileId(r.id)) is null);
}
