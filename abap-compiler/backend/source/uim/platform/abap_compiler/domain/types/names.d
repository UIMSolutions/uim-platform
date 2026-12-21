/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: ABAP program names, package names, e-mail addresses.
module uim.platform.abap_compiler.domain.types.names;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Program names of the ABAP repository: 1-40 characters.
enum size_t maxProgramNameLength = 40;
/// Short text of a program (as in SE38).
enum size_t maxTitleLength = 70;

/// ABAP program name: 1-40 of A-Z, 0-9, "_" and "/" (namespaces such as
/// "/UIM/REPORT"), starting with a letter or "/". Compared case insensitively,
/// stored in upper case.
bool isValidProgramName(string name) pure {
  if (name.length == 0 || name.length > maxProgramNameLength)
    return false;
  auto first = name[0];
  if (!((first >= 'A' && first <= 'Z') || (first >= 'a' && first <= 'z') || first == '/'))
    return false;
  if (first == '/' && name[1 .. $].count('/') != 1)
    return false;
  return name.all!(c => (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '/');
}

void requireProgramName(string name) {
  if (name.strip.length == 0)
    throw AbapException.invalid("error.required", "@field.name");
  if (!isValidProgramName(name.strip))
    throw AbapException.invalid("error.invalidProgramName", name);
}

/// Package (development class): "$TMP", "ZUIM", "/UIM/CORE"; 1-30 characters.
bool isValidPackageName(string name) pure {
  if (name.length == 0 || name.length > 30)
    return false;
  return name.all!(c => (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '/' || c == '$');
}

/// Case insensitive equality of names.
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
    throw AbapException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(isValidProgramName("ZHELLO_WORLD") && isValidProgramName("/UIM/REPORT01") && isValidProgramName("zlow"));
  assert(!isValidProgramName("1ABC") && !isValidProgramName("Z HELLO") && !isValidProgramName("/UIM") && !isValidProgramName(""));
  assert(failsWith(AbapErrorKind.invalid, () { requireProgramName("Z-X"); }));
  assert(isValidPackageName("$TMP") && isValidPackageName("/UIM/CORE") && !isValidPackageName("a b"));
  assert(sameName("zHello", "ZHELLO") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
}
