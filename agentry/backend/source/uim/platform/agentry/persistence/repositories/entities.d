/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.persistence.repositories.entities;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Repository of an entity without special queries.
class EntityRepository(E) : TenantRepository!(E, typeof(E.init.id)) {
  mixin TenantRepositoryTemplate!(EntityRepository, E, typeof(E.init.id));
}
