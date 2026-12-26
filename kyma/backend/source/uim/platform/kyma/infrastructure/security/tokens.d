/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Session tokens of the built-in login: HS256 signed JWTs. They only name the
/// user; permissions are read from the user store with every request.
module uim.platform.kyma.infrastructure.security.tokens;

import std.datetime.systime : Clock;
import std.datetime.timezone : UTC;
import std.exception : enforce;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct SessionClaims {
  TenantId tenantId;
  UserAccountId userId;
  string securityStamp;
}

class SessionTokens {
  protected Hs256TokenVerifier signer;
  protected int ttlMinutes;

  this(string secret, int ttlMinutes) {
    enforce(secret.length >= 32, "jwtSecret needs at least 32 characters");
    enforce(ttlMinutes > 0, "sessionTtlMinutes must be positive");
    signer = (() @trusted => new Hs256TokenVerifier(secret, 0))();
    this.ttlMinutes = ttlMinutes;
  }

  int ttlSeconds() const {
    return ttlMinutes * 60;
  }

  string issue(const UserAccount user) {
    auto now = unixNow();
    return signer.sign(Json.emptyObject
        .set("sub", user.id.value)
        .set("zid", idText(user.tenantId))
        .set("stamp", user.securityStamp)
        .set("iat", now)
        .set("exp", now + ttlSeconds));
  }

  /// False if the token is forged, malformed or expired.
  bool read(string token, out SessionClaims claims) {
    Json payload;
    if (!signer.verify(token, payload) || fieldLong(payload, "exp") <= unixNow())
      return false;
    claims.tenantId = idOf!TenantId(fieldString(payload, "zid"));
    claims.userId = idOf!UserAccountId(fieldString(payload, "sub"));
    claims.securityStamp = fieldString(payload, "stamp");
    return !claims.tenantId.isNull && !claims.userId.isNull && claims.securityStamp.length > 0;
  }

  protected static long unixNow() {
    return Clock.currTime(UTC()).toUnixTime;
  }
}

///
unittest {
  mixin(ShowTest!("SessionTokens"));

  auto tokens = new SessionTokens("0123456789abcdef0123456789abcdef", 10);
  auto user = UserAccount(TenantId("t1"), UserAccountId("ada"));
  user.securityStamp = "s1";
  auto token = tokens.issue(user);
  SessionClaims c;
  assert(tokens.read(token, c) && c.tenantId.value == "t1" && c.userId.value == "ada" && c.securityStamp == "s1");
  assert(!tokens.read(token ~ "x", c) && !tokens.read("", c));
  assert(!new SessionTokens("another-secret-another-secret-123", 10).read(token, c));
}
