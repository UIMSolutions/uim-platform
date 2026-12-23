/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The secret cipher (ISecretCipher): credentials of data
/// connections are sealed at rest as "enc:v1:<base64url(nonce |
/// ciphertext | tag)>" — a SHA-256 HMAC keystream (counter mode) with an
/// encrypt-then-MAC tag over nonce and ciphertext. Encryption and MAC keys
/// are derived from one master key:
///
///   secretKey (configuration, >= 32 characters)
///   else the key file (secretKeyFile; created with a random key on the
///   first start, readable by the owner only) for persistent storages
///   else a random key per process (storage "memory")
///
/// Changing or losing the key makes the stored secrets unreadable
/// ("error.secret").
module uim.platform.datasphere_composer.infrastructure.security.secrets;

import std.base64 : Base64URLNoPadding;
import std.digest.hmac : hmac;
import std.digest.sha : SHA256;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

private ubyte[32] mac(const(ubyte)[] key, const(ubyte)[] data) @trusted {
  return hmac!SHA256(data, key);
}

class HmacSecretCipher : ISecretCipher {
  private ubyte[32] encKey;
  private ubyte[32] macKey;

  this(string masterKey) @trusted {
    enforce(masterKey.length >= 32, "the secret key must have at least 32 characters");
    encKey = mac(cast(const(ubyte)[]) masterKey, cast(const(ubyte)[]) "uim-datasphere-composer/enc/v1");
    macKey = mac(cast(const(ubyte)[]) masterKey, cast(const(ubyte)[]) "uim-datasphere-composer/mac/v1");
  }

  string seal(string plain) @trusted {
    if (plain.length == 0 || isSealed(plain))
      return plain;
    auto nonce = secureRandomBytes(16);
    auto data = cast(const(ubyte)[]) plain;
    auto cipherText = crypt(nonce, data);
    auto tag = mac(macKey[], nonce ~ cipherText);
    return sealedPrefix ~ Base64URLNoPadding.encode(nonce ~ cipherText ~ tag[]).idup;
  }

  string open(string sealed) @trusted {
    if (!isSealed(sealed))
      return sealed;
    ubyte[] raw;
    try
      raw = Base64URLNoPadding.decode(sealed[sealedPrefix.length .. $]);
    catch (Exception)
      throw ComposerException.invalid("error.secret");
    if (raw.length < 48)
      throw ComposerException.invalid("error.secret");
    auto nonce = raw[0 .. 16];
    auto cipherText = raw[16 .. $ - 32];
    auto tag = raw[$ - 32 .. $];
    auto expected = mac(macKey[], nonce ~ cipherText);
    ubyte diff;
    foreach (i; 0 .. 32)
      diff |= expected[i] ^ tag[i];
    if (diff != 0)
      throw ComposerException.invalid("error.secret");
    return cast(string) crypt(nonce, cipherText).idup;
  }

  /// XOR with HMAC(encKey, nonce | counter) blocks.
  private ubyte[] crypt(const(ubyte)[] nonce, const(ubyte)[] data) @trusted {
    auto result = new ubyte[data.length];
    uint counter;
    for (size_t at = 0; at < data.length; at += 32, counter++) {
      ubyte[4] c = [cast(ubyte)(counter >> 24), cast(ubyte)(counter >> 16), cast(ubyte)(counter >> 8), cast(ubyte) counter];
      auto block = mac(encKey[], nonce ~ c[]);
      foreach (i; 0 .. min(32, data.length - at))
        result[at + i] = data[at + i] ^ block[i];
    }
    return result;
  }
}

/// The master key: configured, from the key file (created if missing) or
/// random (persistent = false). generated: a new key was created.
struct MasterKey {
  string key;
  string source; /// "configuration" | "<file>" | "random"
  bool generated;
}

MasterKey resolveMasterKey(string configured, string keyFile, bool persistent) @trusted {
  import std.file : exists, mkdirRecurse, readText, write;
  import std.path : dirName;

  if (configured.length)
    return MasterKey(configured, "configuration");
  if (!persistent || keyFile.length == 0)
    return MasterKey(randomToken(48), "random", true);
  if (exists(keyFile)) {
    auto k = readText(keyFile).strip;
    enforce(k.length >= 32, "the secret key file " ~ keyFile ~ " must hold at least 32 characters");
    return MasterKey(k, keyFile);
  }
  auto dir = dirName(keyFile);
  if (dir.length && dir != "." && !exists(dir))
    mkdirRecurse(dir);
  auto k = randomToken(48);
  write(keyFile, k ~ "\n");
  version (Posix) {
    import core.sys.posix.sys.stat : chmod;
    import std.string : toStringz;

    chmod(keyFile.toStringz, 384); // 0600
  }
  return MasterKey(k, keyFile, true);
}

///
unittest {
  auto c = new HmacSecretCipher("0123456789abcdef0123456789abcdef");
  auto sealed = c.seal("Pa$$w0rd – ü");
  assert(isSealed(sealed) && !sealed.canFind("Pa$$") && c.open(sealed) == "Pa$$w0rd – ü");
  assert(c.seal("same") != c.seal("same"), "random nonce");
  assert(c.seal("") == "" && c.seal(sealed) == sealed && c.open("plain") == "plain");
  auto long_ = "x".replicate(1000);
  assert(c.open(c.seal(long_)) == long_);
  auto other = new HmacSecretCipher("another key of at least thirty-two chars");
  assert(failsWith(ComposerErrorKind.invalid, () { other.open(sealed); }));
  assert(failsWith(ComposerErrorKind.invalid, () { c.open(sealed[0 .. $ - 2] ~ "AA"); }));
  assert(resolveMasterKey("k".replicate(32), "", true).source == "configuration");
  assert(resolveMasterKey("", "", false).generated);
}
