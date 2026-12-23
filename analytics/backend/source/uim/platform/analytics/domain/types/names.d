/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: resource names, endpoint addresses, e-mail addresses.
module uim.platform.analytics.domain.types.names;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Names of connections and assets.
enum size_t maxNameLength = 200;
enum size_t maxDescriptionLength = 1000;

/// A required, printable name of up to maxNameLength characters.
void requireName(string name) {
  requireText(name, "name");
  requireMaxLength(name, maxNameLength, "name");
  if (name.any!(c => c < ' '))
    throw AnalyticsException.invalid("error.controlCharacters", "@field.name");
}

/// "scheme://host…" with one of the schemes, "" is accepted (optional addresses).
void requireAddress(string uri, const string[] schemes, string field) {
  auto u = uri.strip;
  if (u.length == 0)
    return;
  requireMaxLength(u, 500, field);
  auto i = u.indexOf("://");
  auto ok = i > 0 && schemes.canFind(u[0 .. i].toLower) && u.length > i + 3 && !u.any!(c => c <= ' ');
  if (!ok)
    throw AnalyticsException.invalid("error.invalidAddress", "@field." ~ field, uri, schemes.join(", "));
}

/// Trimmed, non-empty, de-duplicated short labels (dimensions, measures,
/// tags) of at most max entries of 100 characters each.
string[] normalizeLabels(const string[] labels, string field, size_t max = 100) {
  string[] result;
  foreach (l; labels) {
    auto t = l.strip;
    if (t.length == 0 || result.canFind(t))
      continue;
    requireMaxLength(t, 100, field);
    if (t.any!(c => c < ' '))
      throw AnalyticsException.invalid("error.controlCharacters", "@field." ~ field);
    result ~= t;
  }
  if (result.length > max)
    throw AnalyticsException.invalid("error.tooMany", "@field." ~ field, max.to!string);
  return result;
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
    throw AnalyticsException.invalid("error.invalidEmail", email);
}

///
unittest {
  requireName("Revenue Q2 / EMEA");
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireName(" "); }));
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireName("a\nb"); }));
  requireAddress("https://dsp.example.com:443", ["http", "https"], "url");
  requireAddress("", ["https"], "url");
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireAddress("file:///etc/passwd", ["https"], "url"); }));
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireAddress("https://", ["https"], "url"); }));
  assert(normalizeLabels([" region ", "", "region", "segment"], "dimensions") == ["region", "segment"]);
  assert(sameName("Revenue", "REVENUE") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
}
