/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Password hashing: PBKDF2-HMAC-SHA256 with a random 16 byte salt, stored as
/// "pbkdf2-sha256$<iterations>$<salt>$<hash>" (base64url).
module uim.platform.agentry.infrastructure.security.passwords;

import deimos.openssl.evp : EVP_sha256, PKCS5_PBKDF2_HMAC;
import std.base64 : Base64URLNoPadding;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class Pbkdf2PasswordHasher : IPasswordHasher {
  protected enum prefix = "pbkdf2-sha256";
  protected int iterations;

  this(int iterations) {
    enforce(iterations >= 1000, "passwordIterations must be at least 1000");
    this.iterations = iterations;
  }

  string hash(string password) {
    auto salt = secureRandomBytes(16);
    return format("%s$%d$%s$%s", prefix, iterations, Base64URLNoPadding.encode(salt),
      Base64URLNoPadding.encode(derive(password, salt, iterations)[]));
  }

  bool verify(string password, string encoded) {
    auto parts = encoded.split("$");
    if (parts.length != 4 || parts[0] != prefix)
      return false;
    try {
      auto rounds = parts[1].to!int;
      if (rounds < 1000 || rounds > 10_000_000)
        return false;
      auto expected = Base64URLNoPadding.decode(parts[3]);
      auto actual = derive(password, Base64URLNoPadding.decode(parts[2]), rounds);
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
    return parts.length != 4 || parts[1] != iterations.to!string;
  }

  protected static ubyte[32] derive(string password, const(ubyte)[] salt, int rounds) @trusted {
    ubyte[32] result;
    enforce(PKCS5_PBKDF2_HMAC(password.ptr, cast(int) password.length, salt.ptr, cast(int) salt.length, rounds,
        EVP_sha256(), cast(int) result.length, result.ptr) == 1, "password hashing failed");
    return result;
  }
}

/// Random bytes of the operating system; fails rather than falling back to weak ones.
ubyte[] secureRandomBytes(size_t n) @trusted {
  import deimos.openssl.rand : RAND_bytes;

  auto bytes = new ubyte[n];
  enforce(RAND_bytes(bytes.ptr, cast(int) n) == 1, "no secure random numbers available");
  return bytes;
}

/// URL safe random text.
string randomToken(size_t bytes) {
  return Base64URLNoPadding.encode(secureRandomBytes(bytes)).idup;
}

///
unittest {
  import std.digest : toHexString, LetterCase;

  mixin(ShowTest!("Pbkdf2PasswordHasher"));

  // published PBKDF2-HMAC-SHA256 test vector (password, salt, 2 iterations)
  auto v = Pbkdf2PasswordHasher.derive("password", cast(const(ubyte)[]) "salt", 2);
  assert(toHexString!(LetterCase.lower)(v) == "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43");
  auto h = new Pbkdf2PasswordHasher(1000);
  auto encoded = h.hash("correct horse");
  assert(encoded != h.hash("correct horse"));
  assert(h.verify("correct horse", encoded) && !h.verify("wrong", encoded) && !h.verify("x", "") && !h.verify("x", "a$b$c$d"));
  assert(!h.needsRehash(encoded) && new Pbkdf2PasswordHasher(2000).needsRehash(encoded));
}
