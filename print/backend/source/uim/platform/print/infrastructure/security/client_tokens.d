/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Adapter of the print client token port: 32 random bytes (URL safe text)
/// as secret, stored as "sha256:<hex>" (secrets are long and random, so a
/// fast hash is sufficient), compared in constant time.
module uim.platform.print.infrastructure.security.client_tokens;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class Sha256ClientTokenService : IClientTokenService {
  string newSecret() {
    return randomToken(32);
  }

  string hash(string secret) @trusted {
    return sha256Text(cast(const(ubyte)[]) secret);
  }

  bool verify(string secret, string stored) {
    auto actual = hash(secret);
    if (actual.length != stored.length)
      return false;
    ubyte diff;
    foreach (i; 0 .. actual.length)
      diff |= actual[i] ^ stored[i];
    return diff == 0;
  }
}

///
unittest {
  auto s = new Sha256ClientTokenService;
  auto secret = s.newSecret();
  auto stored = s.hash(secret);
  assert(secret.length >= 40 && stored.startsWith("sha256:") && !stored.canFind(secret));
  assert(s.verify(secret, stored) && !s.verify(secret ~ "x", stored) && !s.verify(secret, "garbage"));
}
