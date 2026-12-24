/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// File content storages (driven adapters of IFileContentStorage):
///
///   memory      in-process, lost on exit (tests, storage "memory")
///   filesystem  <fileDir>/<tenant>/<key>; written to a temporary file and
///               renamed, so readers never see half written content
///
/// Tenant ids and keys are validated identifiers ([A-Za-z0-9][A-Za-z0-9._-]*),
/// so they cannot leave the directory ("..", "/").
module uim.platform.datasphere_composer.persistence.storages.files;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum string[] fileStorageKinds = ["auto", "memory", "filesystem"];

/// Where file contents live.
struct FileStorageOptions {
  string kind = "auto"; /// auto: memory with storage "memory", else filesystem
  string directory = "data/files";
}

private void requireStorageKey(TenantId t, string key) {
  // ".." is a valid id character sequence only inside a name ("a..b"), never a whole segment
  if (!isValidId(t.value) || !isValidId(key) || key == ".." || t.value == "..")
    throw ComposerException.invalid("error.invalidId", "@field.storageKey", t.value ~ "/" ~ key);
}

class MemoryFileStorage : IFileContentStorage {
  private immutable(ubyte)[][string][string] contents; // tenant → key → bytes

  string kind() {
    return "memory";
  }

  string location() {
    return "";
  }

  void put(TenantId t, string key, const(ubyte)[] content) {
    requireStorageKey(t, key);
    contents[t.value][key] = content.idup;
  }

  immutable(ubyte)[] get(TenantId t, string key) {
    requireStorageKey(t, key);
    if (auto tenant = t.value in contents)
      if (auto c = key in *tenant)
        return *c;
    return null;
  }

  bool exists(TenantId t, string key) {
    return get(t, key) !is null;
  }

  bool remove(TenantId t, string key) {
    requireStorageKey(t, key);
    if (auto tenant = t.value in contents)
      return (*tenant).remove(key);
    return false;
  }

  size_t purgeTenant(TenantId t) {
    auto tenant = t.value in contents;
    if (tenant is null)
      return 0;
    auto n = tenant.length;
    contents.remove(t.value);
    return n;
  }
}

class FilesystemFileStorage : IFileContentStorage {
  protected string root;

  this(string directory) @trusted {
    import std.file : mkdirRecurse, exists;

    enforce(directory.strip.length > 0, "file storage 'filesystem' needs a fileDir");
    root = directory;
    if (!exists(root))
      mkdirRecurse(root);
  }

  string kind() {
    return "filesystem";
  }

  string location() {
    return root;
  }

  protected string pathOf(TenantId t, string key) {
    import std.path : buildPath;

    requireStorageKey(t, key);
    return buildPath(root, t.value, key);
  }

  void put(TenantId t, string key, const(ubyte)[] content) @trusted {
    import std.file : exists, mkdirRecurse, rename, write;
    import std.path : dirName;

    auto path = pathOf(t, key);
    auto dir = dirName(path);
    if (!exists(dir))
      mkdirRecurse(dir);
    auto temp = path ~ ".tmp-" ~ newResourceId();
    write(temp, content);
    rename(temp, path); // atomic on POSIX file systems
  }

  immutable(ubyte)[] get(TenantId t, string key) @trusted {
    import std.file : exists, isFile, read;

    auto path = pathOf(t, key);
    if (!exists(path) || !isFile(path))
      return null;
    return cast(immutable(ubyte)[]) read(path);
  }

  bool exists(TenantId t, string key) @trusted {
    import std.file : fexists = exists;

    return fexists(pathOf(t, key));
  }

  bool remove(TenantId t, string key) @trusted {
    import std.file : fexists = exists, fremove = remove;

    auto path = pathOf(t, key);
    if (!fexists(path))
      return false;
    fremove(path);
    return true;
  }

  size_t purgeTenant(TenantId t) @trusted {
    import std.file : dirEntries, exists, rmdirRecurse, SpanMode;
    import std.path : buildPath;

    if (!isValidId(t.value))
      return 0;
    auto dir = buildPath(root, t.value);
    if (!exists(dir))
      return 0;
    size_t n;
    foreach (e; dirEntries(dir, SpanMode.shallow))
      if (e.isFile)
        n++;
    rmdirRecurse(dir);
    return n;
  }
}

/// The content storage of the options; "auto" follows the document store.
IFileContentStorage createFileStorage(FileStorageOptions o, string documentStorageKind) {
  auto kind = o.kind.strip.toLower;
  if (kind == "auto" || kind.length == 0)
    kind = documentStorageKind == "memory" ? "memory" : "filesystem";
  switch (kind) {
  case "memory":
    return new MemoryFileStorage;
  case "filesystem":
    return new FilesystemFileStorage(o.directory);
  default:
    throw new Exception("Unknown fileStorage '" ~ o.kind ~ "' (allowed: " ~ fileStorageKinds.join(", ") ~ ")");
  }
}

///
unittest {
  import std.file : exists, rmdirRecurse, tempDir;
  import std.path : buildPath;

  auto dir = buildPath(tempDir, "dc-files-" ~ newResourceId());
  scope (exit)
    () @trusted { if (exists(dir)) rmdirRecurse(dir); }();
  IFileContentStorage[] storages = [new MemoryFileStorage, new FilesystemFileStorage(dir)];
  foreach (s; storages) {
    auto t = TenantId("t1");
    s.put(t, "f1", cast(const(ubyte)[]) "hello");
    assert(s.get(t, "f1") == cast(const(ubyte)[]) "hello" && s.exists(t, "f1"), s.kind);
    assert(s.get(TenantId("t2"), "f1") is null, "tenants are isolated");
    s.put(t, "f1", cast(const(ubyte)[]) "bye");
    assert(s.get(t, "f1") == cast(const(ubyte)[]) "bye");
    assert(failsWith(ComposerErrorKind.invalid, () { s.put(t, "../x", [1]); }));
    assert(failsWith(ComposerErrorKind.invalid, () { s.get(TenantId(".."), "x"); }));
    s.put(t, "f2", [1, 2]);
    assert(s.remove(t, "f2") && !s.remove(t, "f2"));
    assert(s.purgeTenant(t) == 1 && s.get(t, "f1") is null);
  }
  assert(createFileStorage(FileStorageOptions.init, "memory").kind == "memory");
}
