/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: names of keystores (file names such as "erp-client.p12"),
/// aliases of key entries and stored passwords, e-mail addresses.
module uim.platform.keystore.domain.types.names;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

private bool isAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

enum size_t maxNameLength = 200;
enum size_t maxAliasLength = 100;

/// Name of a keystore (as in SAP BTP, usually the file name): 1-200
/// characters of letters, digits, ".", "_" and "-", starting with a letter
/// or digit ("erp-client.p12", "truststore.jks").
bool isValidKeystoreName(string name) pure {
  if (name.length == 0 || name.length > maxNameLength || !isAlnum(name[0]))
    return false;
  return name.all!(c => isAlnum(c) || c == '_' || c == '-' || c == '.');
}

void requireKeystoreName(string name, string field = "name") {
  if (name.strip.length == 0)
    throw KstException.invalid("error.required", "@field." ~ field);
  if (!isValidKeystoreName(name))
    throw KstException.invalid("error.invalidName", name);
}

/// Alias of a key entry or a stored password (as in Java keystores): 1-100
/// characters of letters, digits, ".", "_", "-" and "@", starting with a
/// letter or digit. Aliases are compared case insensitively.
bool isValidAlias(string alias_) pure {
  if (alias_.length == 0 || alias_.length > maxAliasLength || !isAlnum(alias_[0]))
    return false;
  return alias_.all!(c => isAlnum(c) || c == '_' || c == '-' || c == '.' || c == '@');
}

void requireAlias(string alias_, string field = "alias") {
  if (alias_.strip.length == 0)
    throw KstException.invalid("error.required", "@field." ~ field);
  if (!isValidAlias(alias_))
    throw KstException.invalid("error.invalidAlias", alias_);
}

/// Case insensitive equality of names and aliases.
bool sameName(string a, string b) {
  import std.uni : icmp;

  return icmp(a, b) == 0;
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
bool isValidEmail(string email) pure {
  auto e = email.strip;
  auto at = e.indexOf('@');
  return at > 0 && at == e.lastIndexOf('@') && e[at + 1 .. $].canFind('.') && !e.canFind(' ') && e[$ - 1] != '.'
    && e.length <= 254;
}

void requireEmail(string email, string field = "email") {
  if (email.strip.length && !isValidEmail(email))
    throw KstException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(isValidKeystoreName("erp-client.p12") && isValidKeystoreName("Trust_Store") && !isValidKeystoreName(".hidden"));
  assert(!isValidKeystoreName("a b") && !isValidKeystoreName("a/b.jks") && !isValidKeystoreName(""));
  assert(failsWith(KstErrorKind.invalid, () { requireKeystoreName("../etc"); }));
  assert(failsWith(KstErrorKind.invalid, () { requireKeystoreName(" "); }));
  assert(isValidAlias("erp-server") && isValidAlias("ops@example.com") && !isValidAlias("-x") && !isValidAlias("a b"));
  assert(failsWith(KstErrorKind.invalid, () { requireAlias("a/b"); }));
  assert(sameName("ERP.p12", "erp.P12") && !sameName("a", "b"));
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
}
