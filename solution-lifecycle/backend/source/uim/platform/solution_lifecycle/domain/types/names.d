/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Names and e-mail addresses.
module uim.platform.solution_lifecycle.domain.types.names;

import uim.platform.solution_lifecycle;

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
    throw SolutionLifecycleException.invalid("error.tooLong", "@field." ~ field, maxNameLength.to!string);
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
    throw SolutionLifecycleException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(sameName("Orders", "ORDERS") && isValidEmail("ops@example.com") && !isValidEmail("ops@example"));
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireName(""); }));
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireEmail("x"); }));
}
