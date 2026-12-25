/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.gateways.credentials;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Driven port: one way hashing of passwords.
interface IPasswordHasher {
  string hash(string password);
  bool verify(string password, string encoded);
  bool needsRehash(string encoded);
}

/// Driven port: issue signed session tokens.
interface ITokenIssuer {
  string issue(const UserAccount user, const string[] scopes, out long expiresIn);
  /// Unguessable text, e.g. for initial passwords.
  string randomSecret();
}
