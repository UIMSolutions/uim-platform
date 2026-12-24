/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the file content storage: opaque blobs per tenant and
/// storage key. The metadata of the files lives in the document store
/// (IStoredFileRepository); this port only keeps the bytes.
module uim.platform.datasphere_composer.ports.storages.files;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

interface IFileContentStorage {
  /// "memory" | "filesystem" (diagnostics)
  string kind();
  /// Where the content lives (directory; "" in memory).
  string location();
  /// Store the content under the key (replaces an existing one).
  void put(TenantId t, string key, const(ubyte)[] content);
  /// The content, or null if there is none.
  immutable(ubyte)[] get(TenantId t, string key);
  bool exists(TenantId t, string key);
  /// Returns false if there was no content.
  bool remove(TenantId t, string key);
  /// Remove every content of the tenant (offboarding); returns the count.
  size_t purgeTenant(TenantId t);
}
