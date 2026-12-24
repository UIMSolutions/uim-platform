/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// File content stores (driven adapters of IFileContentStore):
///
///   memory       in-process (tests, storage "memory")
///   filesystem   <root>/<tenant>/<key>, written atomically (temporary file
///                + rename); tenant and key must be valid ids, so no path
///                ever leaves the root
///   mongodb      see mongo_files (shared by all instances)
module uim.platform.html_repository.persistence.storages.files;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class MemoryFileContentStore : IFileContentStore {
  protected ubyte[][string][string] contents; // tenant → key → bytes

  void write(TenantId t, string key, const(ubyte)[] data) {
    contents[t.value][key] = data.dup;
  }

  ubyte[] read(TenantId t, string key) {
    if (auto tenant = t.value in contents)
      if (auto d = key in *tenant)
        return (*d).dup;
    return null;
  }

  bool exists(TenantId t, string key) {
    if (auto tenant = t.value in contents)
      return (key in *tenant) !is null;
    return false;
  }

  bool remove(TenantId t, string key) {
    if (auto tenant = t.value in contents)
      return (*tenant).remove(key);
    return false;
  }

  size_t purgeTenant(TenantId t) {
    if (auto tenant = t.value in contents) {
      auto n = tenant.length;
      contents.remove(t.value);
      return n;
    }
    return 0;
  }

  string location() {
    return "memory";
  }
}

class FilesystemFileContentStore : IFileContentStore {
  protected string root;

  this(string root) @trusted {
    import std.file : mkdirRecurse, exists;

    enforce(root.strip.length > 0, "the file storage needs a directory (fileDirectory)");
    this.root = root;
    if (!exists(root))
      mkdirRecurse(root);
  }

  void write(TenantId t, string key, const(ubyte)[] data) @trusted {
    import std.file : exists, mkdirRecurse, rename, write_ = write;
    import std.path : buildPath;

    auto dir = tenantDir(t);
    if (!exists(dir))
      mkdirRecurse(dir);
    auto target = pathOf(t, key);
    auto temp = target ~ ".part-" ~ newResourceId();
    write_(temp, data);
    rename(temp, target);
  }

  ubyte[] read(TenantId t, string key) @trusted {
    import std.file : exists, isFile, read_ = read;

    auto p = pathOf(t, key);
    if (!exists(p) || !isFile(p))
      return null;
    return cast(ubyte[]) read_(p);
  }

  bool exists(TenantId t, string key) @trusted {
    import std.file : exists_ = exists, isFile;

    auto p = pathOf(t, key);
    return exists_(p) && isFile(p);
  }

  bool remove(TenantId t, string key) @trusted {
    import std.file : exists_ = exists, remove_ = remove;

    auto p = pathOf(t, key);
    if (!exists_(p))
      return false;
    remove_(p);
    return true;
  }

  size_t purgeTenant(TenantId t) @trusted {
    import std.file : dirEntries, exists_ = exists, rmdirRecurse, SpanMode;

    auto dir = tenantDir(t);
    if (!exists_(dir))
      return 0;
    size_t n;
    foreach (e; dirEntries(dir, SpanMode.shallow))
      if (e.isFile)
        n++;
    rmdirRecurse(dir);
    return n;
  }

  string location() {
    return root;
  }

  protected string tenantDir(TenantId t) @trusted {
    import std.path : buildPath;

    requireId(t.value, "tenant");
    return buildPath(root, t.value);
  }

  protected string pathOf(TenantId t, string key) @trusted {
    import std.path : buildPath;

    requireId(key, "id");
    return buildPath(tenantDir(t), key);
  }
}

enum string[] fileStoreKinds = ["auto", "memory", "filesystem", "mongodb"];

/// The content store of the configuration: "memory", "filesystem", "mongodb"
/// or "auto" (next to the metadata: memory for storage "memory", mongodb for
/// storage "mongodb", else the file system).
IFileContentStore createFileContentStore(string kind, string storageKind, string directory,
  StorageOptions options = StorageOptions.init) {
  auto k = kind.strip.toLower;
  if (k == "auto" || k.length == 0)
    k = storageKind == "memory" || storageKind == "mongodb" ? storageKind : "filesystem";
  switch (k) {
  case "memory":
    return new MemoryFileContentStore;
  case "filesystem":
  case "file":
    return new FilesystemFileContentStore(directory);
  case "mongodb":
    return new MongoFileContentStore(options.mongoUri, options.mongoDatabase);
  default:
    throw new Exception("Unknown fileStore '" ~ kind ~ "' (allowed: " ~ fileStoreKinds.join(", ") ~ ")");
  }
}

///
unittest {
  import std.file : tempDir, rmdirRecurse, exists;
  import std.path : buildPath;

  auto t = TenantId("t");
  auto data = cast(const(ubyte)[]) "hello";
  foreach (store; [
      cast(IFileContentStore) new MemoryFileContentStore,
      new FilesystemFileContentStore(buildPath(tempDir, "hr-files-" ~ newResourceId()))
    ]) {
    store.write(t, "k1", data);
    store.write(t, "k2", data);
    assert(store.exists(t, "k1") && store.read(t, "k1") == data && store.read(t, "nope") is null);
    assert(store.remove(t, "k1") && !store.remove(t, "k1") && !store.exists(t, "k1"));
    assert(store.purgeTenant(t) == 1 && !store.exists(t, "k2"));
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { store.write(t, "../x", data); })
        || store.location == "memory");
    if (store.location != "memory")
      () @trusted { rmdirRecurse(store.location); }();
  }
  assert(cast(MemoryFileContentStore) createFileContentStore("auto", "memory", "") !is null);
}
