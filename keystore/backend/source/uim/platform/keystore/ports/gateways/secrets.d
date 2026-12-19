/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the secret cipher: it seals keystore files, keystore
/// passwords, key entries and stored passwords at rest (adapter in
/// infrastructure/security).
module uim.platform.keystore.ports.gateways.secrets;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Prefix of sealed values ("enc:v1:<base64>").
enum string sealedPrefix = "enc:v1:";

bool isSealed(string value) pure {
  return value.startsWith(sealedPrefix);
}

interface ISecretCipher {
  /// Seal a secret ("" stays ""; sealed values are returned unchanged).
  string seal(string plain);
  /// Open a sealed secret (plain values are returned unchanged); throws
  /// invalid ("error.secret") if the value was sealed with another key.
  string open(string sealed);
}
