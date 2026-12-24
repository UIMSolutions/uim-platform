/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Persistence layer: repositories (driven port implementations), storages
/// (memory, JSON file, SQLite, MongoDB), mappers and record schemas.
module uim.platform.situation_automation.persistence;

public {
  import uim.platform.situation_automation.persistence.mappers;
  import uim.platform.situation_automation.persistence.records;
  import uim.platform.situation_automation.persistence.repositories;
  import uim.platform.situation_automation.persistence.storages;
}
