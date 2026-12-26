/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// File contents: in memory, or one file per content in the file system
/// (<root>/<tenant>/<id>).
module uim.platform.service_manager.persistence.storages.files;

import std.file : exists, mkdirRecurse, read, remove, rename, rmdirRecurse, write;
import std.path : buildPath;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class MemoryFileStorage : IFileStorage {
  protected immutable(ubyte)[][string][string] contents; // tenant → id → bytes

  void put(TenantId tenantId, StoredFileId id, const(ubyte)[] content) {
    contents[tenantId.value][id.value] = content.idup;
  }

  immutable(ubyte)[] read(TenantId tenantId, StoredFileId id) {
    if (auto files = tenantId.value in contents)
      if (auto content = id.value in *files)
        return *content;
    return null;
  }

  void remove(TenantId tenantId, StoredFileId id) {
    if (auto files = tenantId.value in contents)
      (*files).remove(id.value);
  }

  void removeTenant(TenantId tenantId) {
    contents.remove(tenantId.value);
  }
}

class FilesystemFileStorage : IFileStorage {
  protected string root;

  this(string root) {
    this.root = root;
  }

  void put(TenantId tenantId, StoredFileId id, const(ubyte)[] content) @trusted {
    auto path = pathOf(tenantId, id);
    mkdirRecurse(directoryOf(tenantId));
    // a crash never leaves half a file under the final name
    .write(path ~ ".tmp", content);
    rename(path ~ ".tmp", path);
  }

  immutable(ubyte)[] read(TenantId tenantId, StoredFileId id) @trusted {
    auto path = pathOf(tenantId, id);
    return path.exists ? cast(immutable(ubyte)[]) .read(path) : null;
  }

  void remove(TenantId tenantId, StoredFileId id) @trusted {
    auto path = pathOf(tenantId, id);
    if (path.exists)
      .remove(path);
  }

  void removeTenant(TenantId tenantId) @trusted {
    auto directory = directoryOf(tenantId);
    if (directory.exists)
      rmdirRecurse(directory);
  }

  protected string directoryOf(TenantId tenantId) {
    return buildPath(root, segment(tenantId.value));
  }

  protected string pathOf(TenantId tenantId, StoredFileId id) {
    return buildPath(directoryOf(tenantId), segment(id.value));
  }

  /// Ids become path segments: "..", hidden files and separators must not leave the root.
  protected static string segment(string id) {
    requireId(id, "id");
    return id;
  }
}

/// memory → memory, file → directory
IFileStorage createFileStorage(string storage, string directory) {
  if (storage == "file")
    return new FilesystemFileStorage(directory);
  return new MemoryFileStorage;
}

///
unittest {
  import std.file : tempDir;
  import std.uuid : randomUUID;

  auto directory = (() @trusted => buildPath(tempDir, "uim-sm-files-" ~ randomUUID.toString))();
  auto t = TenantId("t1"), other = TenantId("t2");
  auto id = StoredFileId("f1");
  foreach (storage; [createFileStorage("memory", ""), createFileStorage("file", directory)]) {
    storage.put(t, id, [1, 2, 3]);
    storage.put(other, id, [4]);
    assert(storage.read(t, id) == [1, 2, 3] && storage.read(t, StoredFileId("f2")) is null);
    storage.remove(t, id);
    storage.remove(t, id);
    assert(storage.read(t, id) is null && storage.read(other, id) == [4]);
    storage.removeTenant(other);
    assert(storage.read(other, id) is null);
  }
  foreach (bad; ["..", ".", "a/b", ""])
    assert(failsWith(ServiceManagerErrorKind.invalid, () {
        new FilesystemFileStorage(directory).put(TenantId(bad), id, [1]);
      }), bad);
  (() @trusted => rmdirRecurse(directory))();
}
