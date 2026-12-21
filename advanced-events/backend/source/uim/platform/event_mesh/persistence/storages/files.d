/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// File storage adapters: in memory and on the filesystem.
///
/// Filesystem layout: <root>/<tenant>/<id>.bin (the bytes) and
/// <root>/<tenant>/<id>.json (the metadata). Ids are validated
/// ([A-Za-z0-9._-]), so no path can leave the root.
module uim.platform.event_mesh.persistence.storages.files;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// Metadata of a stored file as JSON (filesystem adapter, REST).
Json storedFileJson(const StoredFile f) @trusted {
  auto j = Json.emptyObject;
  j["id"] = f.id.value;
  j["tenantId"] = f.tenantId.value;
  j["name"] = f.name;
  j["folder"] = f.folder;
  j["brokerServiceId"] = f.brokerServiceId;
  j["path"] = f.path;
  j["description"] = f.description;
  j["mimeType"] = f.mimeType;
  j["sizeBytes"] = f.sizeBytes;
  j["sha256"] = f.sha256;
  j["uploadedBy"] = f.uploadedBy;
  j["uploadedAt"] = f.uploadedAt;
  return j;
}

StoredFile storedFileFromJson(Json j) @trusted {
  string s(string k) {
    return k in j && j[k].type == Json.Type.string ? j[k].get!string : "";
  }

  long n(string k) {
    return k in j && (j[k].type == Json.Type.int_ || j[k].type == Json.Type.bigInt) ? j[k].to!long : 0;
  }

  StoredFile f;
  f.id = StoredFileId(s("id"));
  f.tenantId = TenantId(s("tenantId"));
  f.name = s("name");
  f.folder = s("folder");
  f.brokerServiceId = s("brokerServiceId");
  f.description = s("description");
  f.mimeType = s("mimeType");
  f.sizeBytes = n("sizeBytes");
  f.sha256 = s("sha256");
  f.uploadedBy = s("uploadedBy");
  f.uploadedAt = n("uploadedAt");
  return f;
}

class MemoryFileStorage : IFileStorage {
  private StoredFile[string][string] meta; // tenant → id → file
  private immutable(ubyte)[][string][string] bytes;

  void put(const StoredFile file, const(ubyte)[] content) {
    meta[file.tenantId.value][file.id.value] = file;
    bytes[file.tenantId.value][file.id.value] = content.idup;
  }

  StoredFile find(TenantId t, StoredFileId id) {
    if (auto m = t.value in meta)
      if (auto f = id.value in *m)
        return *f;
    return StoredFile.init;
  }

  immutable(ubyte)[] read(TenantId t, StoredFileId id) {
    if (auto m = t.value in bytes)
      if (auto b = id.value in *m)
        return *b;
    return null;
  }

  StoredFile[] list(TenantId t) {
    if (auto m = t.value in meta)
      return m.values;
    return null;
  }

  bool remove(TenantId t, StoredFileId id) {
    auto m = t.value in meta;
    if (m is null || (id.value in *m) is null)
      return false;
    (*m).remove(id.value);
    bytes[t.value].remove(id.value);
    return true;
  }

  size_t removeTenant(TenantId t) {
    auto count = t.value in meta ? meta[t.value].length : 0;
    meta.remove(t.value);
    bytes.remove(t.value);
    return count;
  }

  string location() {
    return "memory";
  }
}

class FilesystemFileStorage : IFileStorage {
  private string root;

  this(string root) {
    this.root = root.length ? root : "data/files";
  }

  private string dirOf(TenantId t) @trusted {
    import std.path : buildPath;

    requireId(t.value, "tenant");
    return buildPath(root, t.value);
  }

  private string pathOf(TenantId t, StoredFileId id, string ext) @trusted {
    import std.path : buildPath;

    requireId(id.value, "fileId");
    return buildPath(dirOf(t), id.value ~ ext);
  }

  void put(const StoredFile file, const(ubyte)[] content) @trusted {
    import std.file : mkdirRecurse, write, rename;

    mkdirRecurse(dirOf(file.tenantId));
    // write to temporary files first: a crash never leaves half a file
    auto bin = pathOf(file.tenantId, file.id, ".bin");
    auto json = pathOf(file.tenantId, file.id, ".json");
    write(bin ~ ".tmp", content);
    write(json ~ ".tmp", storedFileJson(file).toPrettyString);
    rename(bin ~ ".tmp", bin);
    rename(json ~ ".tmp", json);
  }

  StoredFile find(TenantId t, StoredFileId id) @trusted {
    import std.file : exists, readText;

    if (!isValidId(id.value) || !isValidId(t.value))
      return StoredFile.init;
    auto json = pathOf(t, id, ".json");
    if (!exists(json))
      return StoredFile.init;
    try
      return storedFileFromJson(parseJsonString(readText(json)));
    catch (Exception e) {
      logServiceEvent("warning", "unreadable file metadata", Json(["path": Json(json), "error": Json(e.msg)]));
      return StoredFile.init;
    }
  }

  immutable(ubyte)[] read(TenantId t, StoredFileId id) @trusted {
    import std.file : exists, fread = read;

    if (!isValidId(id.value) || !isValidId(t.value))
      return null;
    auto bin = pathOf(t, id, ".bin");
    return exists(bin) ? cast(immutable(ubyte)[]) fread(bin) : null;
  }

  StoredFile[] list(TenantId t) @trusted {
    import std.file : exists, dirEntries, SpanMode;
    import std.path : baseName, stripExtension;

    StoredFile[] files;
    if (!isValidId(t.value) || !exists(dirOf(t)))
      return files;
    foreach (e; dirEntries(dirOf(t), "*.json", SpanMode.shallow)) {
      auto f = find(t, StoredFileId(baseName(e.name).stripExtension));
      if (!f.isNull)
        files ~= f;
    }
    return files;
  }

  bool remove(TenantId t, StoredFileId id) @trusted {
    import std.file : exists, fremove = remove;

    if (!isValidId(id.value) || !isValidId(t.value))
      return false;
    auto found = false;
    foreach (ext; [".bin", ".json"]) {
      auto p = pathOf(t, id, ext);
      if (exists(p)) {
        fremove(p);
        found = true;
      }
    }
    return found;
  }

  size_t removeTenant(TenantId t) @trusted {
    import std.file : exists, rmdirRecurse;

    auto count = list(t).length;
    if (isValidId(t.value) && exists(dirOf(t)))
      rmdirRecurse(dirOf(t));
    return count;
  }

  string location() {
    return root;
  }
}

/// The file storage of a storage kind: memory for "memory", the filesystem otherwise.
IFileStorage createFileStorage(string storageKind, string fileStorageDir) {
  return storageKind == "memory" ? cast(IFileStorage) new MemoryFileStorage
    : cast(IFileStorage) new FilesystemFileStorage(fileStorageDir);
}

///
unittest {
  import std.file : tempDir, rmdirRecurse, exists;
  import std.path : buildPath;

  foreach (store; [cast(IFileStorage) new MemoryFileStorage,
      cast(IFileStorage) new FilesystemFileStorage(buildPath(tempDir, "evm-files-" ~ newResourceId))]) {
    StoredFile f;
    f.tenantId = TenantId("t1");
    f.id = StoredFileId("f1");
    f.name = "a.txt";
    f.sizeBytes = 5;
    store.put(f, cast(const(ubyte)[]) "hello");
    assert(store.find(TenantId("t1"), StoredFileId("f1")).name == "a.txt");
    assert(cast(string) store.read(TenantId("t1"), StoredFileId("f1")) == "hello");
    assert(store.list(TenantId("t1")).length == 1 && store.list(TenantId("t2")).length == 0);
    assert(store.find(TenantId("t1"), StoredFileId("../x")).isNull);
    assert(store.remove(TenantId("t1"), StoredFileId("f1")) && !store.remove(TenantId("t1"), StoredFileId("f1")));
    store.put(f, cast(const(ubyte)[]) "x");
    assert(store.removeTenant(TenantId("t1")) == 1 && store.list(TenantId("t1")).length == 0);
    if (auto fs = cast(FilesystemFileStorage) store)
      if (exists(fs.location))
        rmdirRecurse(fs.location);
  }
}
