/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Who is calling: the verified identity of a request.
module uim.platform.kyma.infrastructure.security.identity;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct RequestIdentity {
  TenantId tenantId;
  UserId userId;
  string userName;
  string[] scopes;
  /// The account of the built-in login (isNull in xsuaa and open mode).
  UserAccount account;

  bool has(string scope_) const {
    return scopes.canFind(scope_);
  }

  /// The caller for the use cases.
  KymaCaller caller() const {
    return KymaCaller(tenantId, userId, scopes.dup);
  }

  void require(string scope_) const {
    caller.require(scope_);
  }

  /// A trusted local adapter (CLI, GUI) with all scopes.
  static RequestIdentity local(string tenant, string user) {
    RequestIdentity who;
    who.tenantId = idOf!TenantId(tenant);
    who.userId = idOf!UserId(user);
    who.userName = user;
    who.scopes = knownScopes.dup;
    return who;
  }
}

/// XSUAA scopes ("<xsappname>.KymaViewer") → scopes of the service.
string[] scopesOfXsuaa(const string[] granted, string appName, bool providerTenant) {
  string[] result;
  foreach (s; knownScopes ~ callbackScope)
    if (granted.canFind(appName ~ "." ~ s) && (s != tenantAdminScope || providerTenant))
      result ~= s;
  return result;
}

///
unittest {
  mixin(ShowTest!("scopesOfXsuaa"));

  assert(scopesOfXsuaa(["app!t1.KymaViewer", "openid"], "app!t1", false) == [viewerScope]);
  assert(scopesOfXsuaa(["other!t1.KymaAdmin"], "app!t1", false).length == 0);
  assert(scopesOfXsuaa(["app!t1.KymaTenantAdmin"], "app!t1", false).length == 0);
  assert(scopesOfXsuaa(["app!t1.KymaTenantAdmin"], "app!t1", true) == [tenantAdminScope]);
}
