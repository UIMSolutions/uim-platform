/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A team category groups teams into high-level domains of the
/// organization (Finance, Procurement, HR, IT …). The code is unique in the
/// tenant.
module uim.platform.responsibility.domain.entities.team_category;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct TeamCategory {
  mixin TenantEntity!TeamCategoryId;

  string name;
  string description;
  string code; /// short unique code ("FIN", "PROC")

  void validate() const {
    requireId(id.value, "categoryId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireOptionalCode(code);
  }
}

///
unittest {
  TeamCategory c;
  c.id = TeamCategoryId("finance");
  assert(failsWith(RspErrorKind.invalid, () { c.validate(); }), "name required");
  c.name = "Finance";
  c.code = "FIN";
  c.validate();
  c.code = "fin";
  assert(failsWith(RspErrorKind.invalid, () { c.validate(); }));
}
