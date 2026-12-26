/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Technical storage drivers.
module uim.platform.kyma.persistence.storages;

public {
  import uim.platform.kyma.persistence.storages.files;
  import uim.platform.kyma.persistence.storages.json_file;
  import uim.platform.kyma.persistence.storages.memory;
  import uim.platform.kyma.persistence.storages.snapshot_store;
  import uim.platform.kyma.persistence.storages.write_batch;
}
