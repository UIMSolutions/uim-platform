/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Repository of the metadata of stored files.
module uim.platform.kyma.persistence.repositories.files;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class StoredFileRepository : KymaRepository!(StoredFile, StoredFileId), IStoredFileRepository {
  this() {
    super();
  }

  this(ITenantStore!(StoredFile, StoredFileId) store) {
    super(store);
  }
}

///
unittest {
  assert(tenantRepositoryTest(new StoredFileRepository()));
}
