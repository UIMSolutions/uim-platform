/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The acting user of a use case with the granted scopes.
module uim.platform.kyma.domain.types.caller;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct KymaCaller {
  TenantId tenantId;
  UserId userId;
  string[] scopes;

  bool has(string scope_) const {
    return scopes.canFind(scope_);
  }

  /// Throws (403) unless the scope is granted.
  void require(string scope_) const {
    if (!has(scope_))
      throw new KymaForbiddenException("The scope " ~ scope_ ~ " is required");
  }

  /// True if the caller holds all the scopes: nobody can hand out, or take
  /// over accounts with, more than the own permissions.
  bool covers(const string[] others) const {
    return others.all!(s => has(s));
  }

  /// A trusted local caller (CLI, bootstrap) with all scopes.
  static KymaCaller system(TenantId tenantId, UserId actor = UserId("system")) {
    return KymaCaller(tenantId, actor, knownScopes.dup);
  }
}
