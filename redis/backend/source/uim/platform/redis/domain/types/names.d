/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: plan codes, instance and binding names (DNS labels),
/// regions, cache keys, e-mail addresses.
module uim.platform.redis.domain.types.names;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

private bool isUpperAlnum(dchar c) pure {
  return (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

private bool isLowerAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
}

/// Short code of a service plan: 1-16 of [A-Z0-9_-], starting with a letter
/// ("STD-1G", "PREMIUM_HA").
bool isValidCode(string code) pure {
  if (code.length == 0 || code.length > 16)
    return false;
  foreach (i, c; code) {
    if (i == 0 && !(c >= 'A' && c <= 'Z'))
      return false;
    if (!isUpperAlnum(c) && c != '_' && c != '-')
      return false;
  }
  return true;
}

/// A required code (upper case is applied by the use cases).
void requireCode(string code, string field = "code") {
  if (code.length == 0)
    throw RdsException.invalid("error.required", "@field." ~ field);
  if (!isValidCode(code))
    throw RdsException.invalid("error.invalidCode", "@field." ~ field, code);
}

/// Instance and binding names are DNS labels (they become host names):
/// 1-63 of [a-z0-9-], starting with a letter, not ending with "-".
bool isValidDnsLabel(string name) pure {
  if (name.length == 0 || name.length > 63 || name[$ - 1] == '-')
    return false;
  foreach (i, c; name) {
    if (i == 0 && !(c >= 'a' && c <= 'z'))
      return false;
    if (!isLowerAlnum(c) && c != '-')
      return false;
  }
  return true;
}

void requireDnsLabel(string name, string field = "name") {
  if (name.length == 0)
    throw RdsException.invalid("error.required", "@field." ~ field);
  if (!isValidDnsLabel(name))
    throw RdsException.invalid("error.invalidName", "@field." ~ field, name);
}

/// Region of a hyperscaler: 2-32 of [a-z0-9-] ("eu10", "us-east-1", "westeurope").
bool isValidRegion(string region) pure {
  return region.length >= 2 && region.length <= 32 && isLowerAlnum(region[0])
    && region.all!(c => isLowerAlnum(c) || c == '-');
}

void requireRegion(string region) {
  if (!isValidRegion(region))
    throw RdsException.invalid("error.invalidRegion", region);
}

/// Maximum length of a cache key (Redis allows 512 MB; the service keeps keys short).
enum size_t maxKeyLength = 512;

/// A cache key: 1-512 bytes without control characters or blanks
/// ("session:4711", "user:{42}:cart").
bool isValidCacheKey(string key) pure {
  if (key.length == 0 || key.length > maxKeyLength)
    return false;
  foreach (char c; key)
    if (c <= 0x20 || c == 0x7f)
      return false;
  return true;
}

void requireCacheKey(string key) {
  if (key.length == 0)
    throw RdsException.invalid("error.required", "@field.key");
  if (!isValidCacheKey(key))
    throw RdsException.invalid("error.invalidKey", key.length > 40 ? key[0 .. 40] ~ "…" : key);
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
void requireEmail(string email, string field = "email") {
  auto e = email.strip;
  if (e.length == 0)
    return;
  auto at = e.indexOf('@');
  if (at <= 0 || at != e.lastIndexOf('@') || !e[at + 1 .. $].canFind('.') || e.canFind(' ') || e[$ - 1] == '.'
    || e.length > 254)
    throw RdsException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(isValidCode("STD-1G") && isValidCode("PREMIUM_HA") && !isValidCode("std") && !isValidCode("1G") && !isValidCode(""));
  assert(failsWith(RdsErrorKind.invalid, () { requireCode(""); }));
  assert(isValidDnsLabel("cache-eu10") && isValidDnsLabel("a") && !isValidDnsLabel("Cache") && !isValidDnsLabel("1a"));
  assert(!isValidDnsLabel("a-") && !isValidDnsLabel("a_b") && !isValidDnsLabel(""));
  assert(failsWith(RdsErrorKind.invalid, () { requireDnsLabel("My Cache"); }));
  assert(isValidRegion("eu10") && isValidRegion("us-east-1") && !isValidRegion("EU10") && !isValidRegion("e"));
  assert(isValidCacheKey("session:4711") && isValidCacheKey("user:{42}:cart") && !isValidCacheKey("a b"));
  assert(!isValidCacheKey("") && !isValidCacheKey("a\tb"));
  assert(failsWith(RdsErrorKind.invalid, () { requireCacheKey("bad key"); }));
  assert(failsWith(RdsErrorKind.invalid, () { requireEmail("ada@example"); }));
  requireEmail("ops@example.com");
}
