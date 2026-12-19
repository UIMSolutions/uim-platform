/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Parsing of the string valued domain enumerations (case insensitive;
/// "NOT_DEPLOYED", "not-deployed" and "notDeployed" name the same value).
module uim.platform.integration_suite.domain.enumerations.parse;

import std.traits : EnumMembers;
import std.uni : icmp;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// All values of a string enum, in declaration order.
string[] domainEnumValues(E)() if (is(E : string) && is(E == enum)) {
  string[] values;
  static foreach (m; EnumMembers!E)
    values ~= cast(string) m;
  return values;
}

private string folded(string s) pure {
  return s.replace("_", "").replace("-", "");
}

/// Parse a string enum value; throws invalid (field: term key, e.g. "status").
E parseDomainEnum(E)(string text, string field) if (is(E : string) && is(E == enum)) {
  auto t = text.strip;
  static foreach (m; EnumMembers!E)
    if (icmp(cast(string) m, t) == 0 || icmp(folded(cast(string) m), folded(t)) == 0)
      return m;
  throw IsuException.invalid("error.invalidValue", "@field." ~ field, text, domainEnumValues!E.join(", "));
}

/// Parse or fall back to a default (empty text → default).
E parseDomainEnumOr(E)(string text, E fallback, string field) if (is(E : string) && is(E == enum)) {
  return text.strip.length == 0 ? fallback : parseDomainEnum!E(text, field);
}

/// Parse, returning the fallback for unknown values (tolerant record reading).
E domainEnumOr(E)(string text, E fallback) if (is(E : string) && is(E == enum)) {
  try
    return parseDomainEnumOr!E(text, fallback, "value");
  catch (IntegrationSuiteException)
    return fallback;
}

///
unittest {
  assert(parseDomainEnum!RuntimeStatus("NOT_DEPLOYED", "status") == RuntimeStatus.notDeployed);
  assert(parseDomainEnum!RuntimeStatus("not-deployed", "status") == RuntimeStatus.notDeployed);
  assert(parseDomainEnum!AdapterType("SUCCESSFACTORS", "adapter") == AdapterType.successFactors);
  assert(parseDomainEnumOr!ApiStatus("", ApiStatus.draft, "status") == ApiStatus.draft);
  assert(domainEnumOr!MessageStatus("garbage", MessageStatus.completed) == MessageStatus.completed);
  assert(failsWith(IsuErrorKind.invalid, () { parseDomainEnum!PartnerType("alien", "partnerType"); }));
  assert(domainEnumValues!QueueStatus == ["active", "suspended"]);
}
