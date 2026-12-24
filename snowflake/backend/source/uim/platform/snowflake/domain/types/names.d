/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Names, e-mail addresses and links.
module uim.platform.snowflake.domain.types.names;

import uim.platform.snowflake;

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
    throw SnowflakeException.invalid("error.tooLong", "@field." ~ field, maxNameLength.to!string);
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
    throw SnowflakeException.invalid("error.invalidEmail", email);
}

/// "" or an absolute http(s) URL (links of the user interface).
void requireHttpUrl(string url, string field) {
  auto u = url.strip;
  if (u.length == 0)
    return;
  requireMaxLength(u, 2000, field);
  auto lower = u.toLower;
  auto rest = lower.startsWith("https://") ? u[8 .. $] : lower.startsWith("http://") ? u[7 .. $] : "";
  if (rest.length == 0 || rest[0] == '/' || u.any!(c => c <= ' ' || c == '"' || c == '<' || c == '>'))
    throw SnowflakeException.invalid("error.invalidUrl", "@field." ~ field, url);
}

///
unittest {
  assert(sameName("Orders", "ORDERS") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
  assert(failsWith(SnowflakeErrorKind.invalid, () { requireName(""); }));
  assert(failsWith(SnowflakeErrorKind.invalid, () { requireEmail("x"); }));
  requireHttpUrl("https://acme.snowflakecomputing.com/console", "organizationUrl");
  foreach (bad; ["javascript:alert(1)", "https://", "ftp://x", "https://a b"])
    assert(failsWith(SnowflakeErrorKind.invalid, () { requireHttpUrl(bad, "organizationUrl"); }), bad);
}
