/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Session tokens of the built-in login: HS256 signed JWTs. They name tenant,
/// user and session version; roles are always read from the user store.
module uim.platform.agentry.infrastructure.security.tokens;

import std.datetime.systime : Clock;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class SessionTokens : ITokenIssuer {
  protected Hs256TokenVerifier signer;
  protected long ttlSeconds;
  protected enum issuerName = "uim-agentry";

  this(string secret, long ttlSeconds) {
    enforce(secret.length >= 32, "jwtSecret needs at least 32 characters");
    enforce(ttlSeconds >= 60, "tokenTtlMinutes must be positive");
    this.signer = new Hs256TokenVerifier(secret, 5);
    this.ttlSeconds = ttlSeconds;
  }

  string issue(const UserAccount user, const string[] scopes, out long expiresIn) {
    auto now = unixNow();
    expiresIn = ttlSeconds;
    return signer.sign(Json.emptyObject
        .set("iss", issuerName).set("sub", user.id.value).set("zid", user.tenantId.value)
        .set("ver", user.sessionVersion).set("iat", now).set("exp", now + ttlSeconds).set("jti", randomToken(12)));
  }

  string randomSecret() {
    return randomToken(12);
  }

  /// Verified claims of a token; false if it is forged, expired or not ours.
  bool read(string token, out SessionClaims result) {
    Json claims;
    if (!signer.verify(token, claims) || claims.fieldString("iss") != issuerName || claims.fieldLong("exp") == 0)
      return false;
    result.tenantId = tenantIdOf(claims.fieldString("zid"));
    result.userName = claims.fieldString("sub");
    result.sessionVersion = cast(int) claims.fieldLong("ver", -1);
    result.tokenId = claims.fieldString("jti");
    result.expiresAt = claims.fieldLong("exp");
    return true;
  }

  static long unixNow() @trusted {
    return Clock.currTime.toUnixTime;
  }
}

///
unittest {
  mixin(ShowTest!("SessionTokens"));

  auto tokens = new SessionTokens("0123456789abcdef0123456789abcdef", 600);
  auto u = UserAccount(TenantId("t1"), UserAccountId("ada"));
  u.sessionVersion = 3;
  long ttl;
  auto token = tokens.issue(u, [], ttl);
  SessionClaims c;
  assert(tokens.read(token, c) && ttl == 600);
  assert(c.tenantId.value == "t1" && c.userName == "ada" && c.sessionVersion == 3 && c.tokenId.length);
  assert(!tokens.read(token[0 .. $ - 2] ~ "xx", c));
  assert(!new SessionTokens("another secret, also long enough!", 600).read(token, c));
}
