/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the file storage: the metadata and the bytes of stored
/// files, per tenant. Implementations: in memory (tests, storage "memory")
/// and on the filesystem (one directory per tenant).
module uim.platform.solution_lifecycle.ports.storages.files;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

interface IFileStorage {
  /// Store (or replace) a file with its content.
  void put(const StoredFile file, const(ubyte)[] content);
  /// The metadata (StoredFile.init if missing).
  StoredFile find(TenantId t, StoredFileId id);
  /// The content (null if missing).
  immutable(ubyte)[] read(TenantId t, StoredFileId id);
  /// All files of the tenant.
  StoredFile[] list(TenantId t);
  /// Remove the file; returns false if it did not exist.
  bool remove(TenantId t, StoredFileId id);
  /// Remove every file of the tenant (offboarding); returns the number removed.
  size_t removeTenant(TenantId t);
  /// Where the files are kept (diagnostics).
  string location();
}
