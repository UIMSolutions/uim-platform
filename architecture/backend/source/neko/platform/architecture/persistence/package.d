/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Persistence layer: driven adapters of the repository ports over the
/// document store (records, mappers, repositories, store factory).
module neko.platform.architecture.persistence;

public {
  import neko.platform.architecture.persistence.records;
  import neko.platform.architecture.persistence.mappers;
  import neko.platform.architecture.persistence.repositories;
  import neko.platform.architecture.persistence.storages;
}
