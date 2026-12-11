/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Persistence layer: repositories (driven port implementations), storages
/// (memory, JSON file, SQLite, MongoDB), mappers and record schemas.
module uim.platform.customer_identity.persistence;

public {
  import uim.platform.customer_identity.persistence.mappers;
  import uim.platform.customer_identity.persistence.records;
  import uim.platform.customer_identity.persistence.repositories;
  import uim.platform.customer_identity.persistence.storages;
}
