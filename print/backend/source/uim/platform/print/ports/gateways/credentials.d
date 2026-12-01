/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the built-in login (password hashing, token issuing) and
/// of the print client tokens
/// (adapters in infrastructure/security).
module uim.platform.print.ports.gateways.credentials;

import uim.platform.print;

mixin(ShowModule!());

@safe:

interface IPasswordHasher {
  /// Salted, slow hash in a self-describing text form.
  string hash(string password);
  /// Constant time comparison with a stored hash.
  bool verify(string password, string encoded);
  /// True if the stored hash uses weaker parameters than the current ones.
  bool needsRehash(string encoded);
}

struct IssuedToken {
  string accessToken;
  string tokenType = "Bearer";
  long expiresIn; /// seconds
  long expiresAt; /// unix time
}

interface ITokenIssuer {
  /// A signed access token (JWT) for the user with the given scopes and roles.
  IssuedToken issue(TenantId t, const UserAccount user, const string[] scopes);
}

/// Secrets of the print client tokens ("<clientId>.<secret>"): random
/// generation and a one-way hash for storage (adapter in infrastructure/security).
interface IClientTokenService {
  /// A new random secret (URL safe text).
  string newSecret();
  /// The stored form of a secret ("sha256:<hex>").
  string hash(string secret);
  /// Constant time comparison of a secret with its stored hash.
  bool verify(string secret, string stored);
}
