/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The authenticated caller of a request. Only the SecurityGate creates
/// identities; adapters read them with identityOf(req).
module uim.platform.agentry.infrastructure.security.identity;

import std.variant : Variant;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct RequestIdentity {
  TenantId tenantId;
  UserId userId;
  string[] scopes;
  SessionClaims claims; /// built-in login only
  UserAccount user; /// built-in login only

  bool has(string scope_) const {
    return scopes.canFind(scope_);
  }
}

private enum contextKey = "agentry.identity";

/// Attach the caller to the request.
void attachIdentity(HTTPServerRequest req, RequestIdentity identity) @trusted {
  req.context[contextKey] = Variant(identity);
}

/// The caller of the request. A request that did not pass the SecurityGate has
/// no identity and therefore no scopes.
RequestIdentity identityOf(HTTPServerRequest req) @trusted {
  auto v = contextKey in req.context;
  return v is null ? RequestIdentity.init : v.get!RequestIdentity;
}
