/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Names, routes, versions, languages and e-mail addresses.
module uim.platform.datasphere_composer.domain.types.names;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum size_t maxNameLength = 100;
enum size_t maxDescriptionLength = 2000;

/// Case insensitive equality of names.
bool sameName(string a, string b) {
  import std.uni : icmp;

  return icmp(a, b) == 0;
}

/// Required, at most maxNameLength characters.
void requireName(string name, string field = "name") {
  requireText(name, field);
  if (name.walkLength > maxNameLength)
    throw ComposerException.invalid("error.tooLong", "@field." ~ field, maxNameLength.to!string);
}

/// "Customer List" → "customer-list" (default routes; "" if nothing is left).
string slugOf(string name) pure {
  string slug;
  foreach (c; name.toLower) {
    if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'))
      slug ~= c;
    else if (slug.length && slug[$ - 1] != '-')
      slug ~= '-';
  }
  return slug.stripRight("-");
}

/// Route of a page: "/" or "/customers/:id" — segments of [A-Za-z0-9._-],
/// parameters start with ":".
bool isValidRoute(string route) pure {
  if (route == "/")
    return true;
  if (route.length < 2 || route.length > 200 || route[0] != '/' || route[$ - 1] == '/')
    return false;
  foreach (segment; route[1 .. $].splitter('/')) {
    auto s = segment.startsWith(":") ? segment[1 .. $] : segment;
    if (s.length == 0 || !s.all!(c => (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
        || c == '-' || c == '_' || c == '.'))
      return false;
  }
  return true;
}

void requireRoute(string route) {
  if (!isValidRoute(route))
    throw ComposerException.invalid("error.invalidRoute", route);
}

/// A version: up to four numbers and an optional suffix ("1.0.0", "2.1", "1.0.0-beta.2").
bool isValidVersion(string v) pure {
  if (v.length == 0 || v.length > 40)
    return false;
  auto dash = v.indexOf('-');
  auto numbers = dash < 0 ? v : v[0 .. dash];
  if (dash >= 0 && (dash + 1 == v.length || !v[dash + 1 .. $].all!(c => (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
      || (c >= '0' && c <= '9') || c == '.' || c == '-')))
    return false;
  auto parts = numbers.split(".");
  return parts.length <= 4 && parts.all!(p => p.length > 0 && p.length <= 9 && p.all!(c => c >= '0' && c <= '9'));
}

void requireVersion(string v) {
  if (!isValidVersion(v))
    throw ComposerException.invalid("error.invalidVersion", v);
}

/// A language tag of an application: "en", "de-DE".
void requireLanguageTag(string tag) {
  auto ok = tag.length >= 2 && tag.length <= 12 && tag[0] != '-' && tag[$ - 1] != '-'
    && tag.all!(c => (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-');
  if (!ok)
    throw ComposerException.invalid("error.invalidLanguage", tag);
}

/// "" or an http(s) address (optionally a path of this server).
void requireUrl(string url, string field, bool allowPath = false) {
  if (url.length == 0)
    return;
  auto rest = url.startsWith("https://") ? url[8 .. $] : url.startsWith("http://") ? url[7 .. $] : "";
  auto ok = (rest.length > 0 && rest[0] != '/') || (allowPath && url.startsWith("/") && !url.startsWith("//"));
  if (!ok || url.length > 2000 || url.any!(c => c <= ' ' || c == '"' || c == '<' || c == '>'))
    throw ComposerException.invalid("error.invalidUrl", "@field." ~ field, url);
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
    throw ComposerException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(slugOf("Customer List") == "customer-list" && slugOf(" Über uns! ") == "ber-uns" && slugOf("??") == "");
  assert(isValidRoute("/") && isValidRoute("/customers/:id") && !isValidRoute("customers") && !isValidRoute("/a//b")
      && !isValidRoute("/a/") && !isValidRoute("/a b") && !isValidRoute("/:"));
  assert(isValidVersion("1.0.0") && isValidVersion("2.1-beta.2") && !isValidVersion("v1") && !isValidVersion("1..0")
      && !isValidVersion("1.0-"));
  assert(failsWith(ComposerErrorKind.invalid, () { requireLanguageTag("e n"); }));
  requireLanguageTag("de-DE");
  requireUrl("https://example.com/api", "baseUrl");
  requireUrl("/icons/app.svg", "iconUrl", true);
  assert(failsWith(ComposerErrorKind.invalid, () { requireUrl("javascript:alert(1)", "iconUrl", true); }));
  assert(failsWith(ComposerErrorKind.invalid, () { requireUrl("//evil.example", "iconUrl", true); }));
  assert(sameName("Orders", "ORDERS") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
}
