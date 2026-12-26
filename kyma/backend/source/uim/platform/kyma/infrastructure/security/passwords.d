/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Credential adapter: PBKDF2-HMAC-SHA256 with a random salt, secrets from the
/// operating system. Stored form: "pbkdf2-sha256$<iterations>$<salt>$<hash>".
module uim.platform.kyma.infrastructure.security.passwords;

import std.base64 : Base64URLNoPadding;
import deimos.openssl.evp : EVP_sha256, PKCS5_PBKDF2_HMAC;
import std.exception : enforce;
import std.stdio : File;
import std.string : representation;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

enum pbkdf2Prefix = "pbkdf2-sha256";

/// PBKDF2 (RFC 8018), 32 bytes. OpenSSL is much faster than Phobos' HMAC; this
/// matters because hashing blocks the event loop.
ubyte[32] pbkdf2Sha256(const(ubyte)[] password, const(ubyte)[] salt, uint iterations) @trusted {
  ubyte[32] key;
  auto ok = PKCS5_PBKDF2_HMAC(cast(const(char)*) password.ptr, cast(int) password.length, salt.ptr,
    cast(int) salt.length, cast(int) iterations, EVP_sha256(), cast(int) key.length, key.ptr);
  enforce(ok == 1, "PBKDF2 failed");
  return key;
}

/// Bytes from /dev/urandom. Fails rather than falling back to a weak source.
ubyte[] secureRandomBytes(size_t n) @trusted {
  auto buffer = new ubyte[n];
  auto got = File("/dev/urandom", "rb").rawRead(buffer);
  enforce(got.length == n, "Cannot read secure random bytes");
  return buffer;
}

class Pbkdf2CredentialService : ICredentialService {
  protected uint iterations;

  this(uint iterations) {
    enforce(iterations >= 1000, "passwordIterations must be at least 1000");
    this.iterations = iterations;
  }

  string hash(string password) {
    auto salt = secureRandomBytes(16);
    auto digest = pbkdf2Sha256(password.representation, salt, iterations);
    return "%s$%d$%s$%s".format(pbkdf2Prefix, iterations, Base64URLNoPadding.encode(salt),
      Base64URLNoPadding.encode(digest[]));
  }

  bool verify(string password, string encoded) {
    auto parts = encoded.split("$");
    if (parts.length != 4 || parts[0] != pbkdf2Prefix)
      return false;
    try {
      auto expected = Base64URLNoPadding.decode(parts[3]);
      auto actual = pbkdf2Sha256(password.representation, Base64URLNoPadding.decode(parts[2]), parts[1].to!uint);
      if (expected.length != actual.length)
        return false;
      ubyte difference;
      foreach (i, b; actual)
        difference |= b ^ expected[i];
      return difference == 0;
    } catch (Exception)
      return false;
  }

  bool needsRehash(string encoded) {
    auto parts = encoded.split("$");
    try
      return parts.length != 4 || parts[0] != pbkdf2Prefix || parts[1].to!uint < iterations;
    catch (Exception)
      return true;
  }

  string randomSecret(size_t bytes = 18) {
    return Base64URLNoPadding.encode(secureRandomBytes(bytes)).idup;
  }
}

///
unittest {
  import std.digest : LetterCase, toHexString;

  mixin(ShowTest!("Pbkdf2CredentialService"));

  auto v = pbkdf2Sha256("password".representation, "salt".representation, 2);
  assert(toHexString!(LetterCase.lower)(v) == "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43");

  auto service = new Pbkdf2CredentialService(1000);
  auto h = service.hash("correct horse");
  assert(h != service.hash("correct horse"));
  assert(service.verify("correct horse", h) && !service.verify("wrong", h) && !service.verify("x", "garbage"));
  assert(!service.needsRehash(h) && new Pbkdf2CredentialService(2000).needsRehash(h));
}
