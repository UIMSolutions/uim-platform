/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: flag names (the key of the SDKs), attribute names, labels,
/// identifiers of the evaluation context and e-mail addresses.
module uim.platform.feature_flags.domain.types.names;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

private bool isAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

/// Name of a flag (the key the applications ask for): 1-128 of
/// [A-Za-z0-9._-], starting with a letter or digit ("new-checkout",
/// "ui.darkMode", "search_v2").
bool isValidFlagName(string name) pure {
  if (name.length == 0 || name.length > 128 || !isAlnum(name[0]))
    return false;
  return name.all!(c => isAlnum(c) || c == '.' || c == '_' || c == '-');
}

void requireFlagName(string name) {
  if (name.strip.length == 0)
    throw FflException.invalid("error.required", "@field.name");
  if (!isValidFlagName(name))
    throw FflException.invalid("error.invalidFlagName", name);
}

/// Name of a context attribute: 1-64 of [A-Za-z0-9._-] ("country", "plan", "app.version").
bool isValidAttributeName(string name) pure {
  return name.length >= 1 && name.length <= 64 && isAlnum(name[0])
    && name.all!(c => isAlnum(c) || c == '.' || c == '_' || c == '-');
}

void requireAttributeName(string name) {
  if (!isValidAttributeName(name))
    throw FflException.invalid("error.invalidAttribute", name);
}

/// "key=value" → key and value (blanks trimmed); false without "=" or with an invalid key.
bool splitPair(string pair, out string key, out string value) pure {
  auto eq = pair.indexOf('=');
  if (eq <= 0)
    return false;
  key = pair[0 .. eq].strip;
  value = pair[eq + 1 .. $].strip;
  return isValidAttributeName(key);
}

/// "country=DE", "plan=gold" → ["country": "DE", "plan": "gold"] (the last
/// value of a key wins). Throws invalid for malformed pairs.
string[string] attributeMap(const string[] pairs) {
  string[string] map;
  foreach (p; pairs) {
    if (p.strip.length == 0)
      continue;
    string k, v;
    if (!splitPair(p, k, v))
      throw FflException.invalid("error.invalidPair", p);
    map[k] = v;
  }
  return map;
}

/// At most 20 labels of 1-64 characters.
void requireLabels(const string[] labels) {
  if (labels.length > 20)
    throw FflException.invalid("error.tooManyLabels", "20");
  foreach (l; labels)
    requireMaxLength(l, 64, "labels");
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
    throw FflException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(isValidFlagName("new-checkout") && isValidFlagName("ui.darkMode") && !isValidFlagName(".x"));
  assert(!isValidFlagName("") && !isValidFlagName("a b"));
  assert(failsWith(FflErrorKind.invalid, () { requireFlagName("bad name"); }));
  assert(isValidAttributeName("app.version") && !isValidAttributeName("-x"));
  assert(attributeMap([" country = DE", "plan=gold", "country=AT", ""]) == ["country": "AT", "plan": "gold"]);
  assert(failsWith(FflErrorKind.invalid, () { attributeMap(["novalue"]); }));
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
  assert(failsWith(FflErrorKind.invalid, () { requireLabels(new string[21]); }));
}
