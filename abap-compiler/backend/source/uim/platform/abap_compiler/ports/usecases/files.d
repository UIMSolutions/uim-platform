/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage (ABAP sources, transports, documents).
/// Reading and downloading needs Read, uploading Develop; deleting is
/// allowed to the uploader (Develop) and to Admin.
module uim.platform.abap_compiler.ports.usecases.files;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

interface IManageFiles {
  StoredFile upload(UploadFileCommand c);
  StoredFile get(TenantId t, StoredFileId id, const Caller caller);
  /// The files of the tenant (optionally of one folder), newest first.
  StoredFile[] list(TenantId t, const Caller caller, string folder = null);
  /// The bytes (audited).
  immutable(ubyte)[] content(TenantId t, StoredFileId id, const Caller caller);
  void remove(TenantId t, StoredFileId id, const Caller caller);
  /// Distinct folders of the tenant.
  string[] folders(TenantId t, const Caller caller);
  /// Count and total size in bytes.
  long[2] usage(TenantId t, const Caller caller);
}
