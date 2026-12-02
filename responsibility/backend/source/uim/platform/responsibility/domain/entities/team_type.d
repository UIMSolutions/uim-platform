/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A team type classifies teams within a category ("Cost-center team" in
/// "Finance", "Purchasing group" in "Procurement").
module uim.platform.responsibility.domain.entities.team_type;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct TeamType {
  mixin TenantEntity!TeamTypeId;

  string name;
  string description;
  string code;
  TeamCategoryId categoryId;

  void validate() const {
    requireId(id.value, "teamTypeId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireOptionalCode(code);
    requireId(categoryId.value, "categoryId");
  }
}

///
unittest {
  TeamType t;
  t.id = TeamTypeId("cost-center");
  t.name = "Cost-center team";
  assert(failsWith(RspErrorKind.invalid, () { t.validate(); }), "category required");
  t.categoryId = TeamCategoryId("finance");
  t.validate();
}
