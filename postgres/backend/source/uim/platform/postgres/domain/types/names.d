/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Names, SQL identifiers, host names and e-mail addresses.
module uim.platform.postgres.domain.types.names;

import uim.platform.postgres;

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
    throw PostgresException.invalid("error.tooLong", "@field." ~ field, maxNameLength.to!string);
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
    throw PostgresException.invalid("error.invalidEmail", email);
}

/// An SQL identifier that needs no quotes: a letter or "_", then letters,
/// digits and "_"; at most 63 characters (databases, users, schemas).
void requireSqlName(string name, string field) {
  requireText(name, field);
  static bool letter(char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
  }

  auto valid = name.length <= 63 && letter(name[0]);
  foreach (char c; name)
    valid = valid && (letter(c) || (c >= '0' && c <= '9'));
  if (!valid)
    throw PostgresException.invalid("error.invalidName", "@field." ~ field, name);
}

/// "" or a host name / IPv4 address (letters, digits, "." and "-").
void requireHostName(string host, string field) {
  if (host.length == 0)
    return;
  auto valid = host.length <= 253 && host[0] != '.' && host[0] != '-' && host[$ - 1] != '-' && !host.canFind("..");
  foreach (char c; host)
    valid = valid && ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-');
  if (!valid)
    throw PostgresException.invalid("error.invalidHost", "@field." ~ field, host);
}

///
unittest {
  assert(sameName("Orders", "ORDERS") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
  assert(failsWith(PostgresErrorKind.invalid, () { requireName(""); }));
  assert(failsWith(PostgresErrorKind.invalid, () { requireEmail("x"); }));
  requireSqlName("app_user_1", "username");
  foreach (bad; ["", "1a", "a-b", "a b", "ä"])
    assert(failsWith(PostgresErrorKind.invalid, () { requireSqlName(bad, "username"); }), bad);
  requireHostName("db-1.eu.example.com", "host");
  foreach (bad; ["a b", "http://x", "-a", "a..b", "x/y"])
    assert(failsWith(PostgresErrorKind.invalid, () { requireHostName(bad, "host"); }), bad);
}
