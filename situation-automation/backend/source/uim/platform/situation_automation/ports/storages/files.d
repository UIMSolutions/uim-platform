/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the file content store: the bytes of the stored files,
/// addressed by tenant and key (the id of the file). Implementations: in
/// memory (tests, storage "memory") and the file system (one directory per
/// tenant).
module uim.platform.situation_automation.ports.storages.files;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

interface IFileContentStore {
  /// Store (or replace) the content.
  void write(TenantId t, string key, const(ubyte)[] data);
  /// The content, or null if it does not exist.
  ubyte[] read(TenantId t, string key);
  bool exists(TenantId t, string key);
  /// Returns false if there was no content.
  bool remove(TenantId t, string key);
  /// Remove every content of the tenant (offboarding); returns the count.
  size_t purgeTenant(TenantId t);
  /// Where the contents live (diagnostics).
  string location();
}
