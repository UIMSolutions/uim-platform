/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port: password hashing and random secrets.
module uim.platform.kyma.ports.gateways.credentials;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

interface ICredentialService {
  /// Salted, slow, self-describing hash.
  string hash(string password);
  /// Constant time comparison with a stored hash.
  bool verify(string password, string encoded);
  /// True if the hash was made with weaker parameters than the current ones.
  bool needsRehash(string encoded);
  /// URL safe text from cryptographically secure random bytes.
  string randomSecret(size_t bytes = 18);
}
