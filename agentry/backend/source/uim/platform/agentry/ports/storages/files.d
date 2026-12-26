/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port: the bytes of stored files (their metadata is an entity).
module uim.platform.agentry.ports.storages.files;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

interface IFileStorage {
  void put(TenantId tenantId, StoredFileId id, const(ubyte)[] content);
  /// null if there is no such content.
  immutable(ubyte)[] read(TenantId tenantId, StoredFileId id);
  void remove(TenantId tenantId, StoredFileId id);
  /// Offboarding: delete all contents of a tenant.
  void removeTenant(TenantId tenantId);
}
