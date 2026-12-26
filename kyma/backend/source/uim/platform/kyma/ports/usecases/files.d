/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage. Errors are KymaExceptions.
module uim.platform.kyma.ports.usecases.files;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

interface IManageFilesUseCase {
  /// Ordered by path.
  StoredFile[] list(KymaCaller caller);
  StoredFile get(KymaCaller caller, StoredFileId id);
  immutable(ubyte)[] content(KymaCaller caller, StoredFileId id);
  StoredFile upload(KymaCaller caller, FileSpec spec, const(ubyte)[] content);
  /// Rename, move or describe; the content of a file never changes.
  StoredFile update(KymaCaller caller, StoredFileId id, FileSpec spec);
  void remove(KymaCaller caller, StoredFileId id);
  FileUsage usage(KymaCaller caller);
  /// Largest accepted file.
  long maxFileBytes();
}
