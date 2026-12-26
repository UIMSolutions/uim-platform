/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A role: a named set of scopes, assigned to users.
module uim.platform.kyma.domain.entities.role;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct KymaRole {
  mixin TenantEntity!RoleId;

  string name;
  string description;
  string[] scopes;
  bool builtIn; /// delivered roles cannot be changed or deleted
}
