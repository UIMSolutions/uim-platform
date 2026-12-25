/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.role;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// A role bundles scopes (Read, Operate, Manage, Admin).
struct Role {
  mixin TenantEntity!(RoleId);

  string name;
  string description;
  string[] scopes;
  @readOnly bool builtIn;
}
