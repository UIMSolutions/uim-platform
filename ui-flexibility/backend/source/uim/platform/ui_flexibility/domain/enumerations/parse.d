/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Parsing of the string valued domain enumerations (case insensitive;
/// "customer_base" and "customerBase" both name CUSTOMER_BASE).
module uim.platform.ui_flexibility.domain.enumerations.parse;

import std.traits : EnumMembers;
import std.uni : icmp;
import uim.platform.ui_flexibility;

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

/// Parse a string enum value; throws invalid (field: term key, e.g. "layer").
E parseDomainEnum(E)(string text, string field) if (is(E : string) && is(E == enum)) {
  auto t = text.strip;
  static foreach (m; EnumMembers!E)
    if (icmp(cast(string) m, t) == 0 || icmp(folded(cast(string) m), folded(t)) == 0)
      return m;
  throw FlxException.invalid("error.invalidValue", "@field." ~ field, text, domainEnumValues!E.join(", "));
}

/// Parse or fall back to a default (empty text → default).
E parseDomainEnumOr(E)(string text, E fallback, string field) if (is(E : string) && is(E == enum)) {
  return text.strip.length == 0 ? fallback : parseDomainEnum!E(text, field);
}

/// Parse, returning the fallback for unknown values (tolerant record reading).
E domainEnumOr(E)(string text, E fallback) if (is(E : string) && is(E == enum)) {
  try
    return parseDomainEnumOr!E(text, fallback, "value");
  catch (FlexibilityException)
    return fallback;
}

///
unittest {
  assert(parseDomainEnum!FlexLayer("customer", "layer") == FlexLayer.customer);
  assert(parseDomainEnum!FlexLayer("customerBase", "layer") == FlexLayer.customerBase);
  assert(parseDomainEnum!FlexLayer("CUSTOMER_BASE", "layer") == FlexLayer.customerBase);
  assert(parseDomainEnumOr!FlexVisibility("", FlexVisibility.private_, "visibility") == FlexVisibility.private_);
  assert(domainEnumOr!FlexVersionStatus("garbage", FlexVersionStatus.draft) == FlexVersionStatus.draft);
  assert(failsWith(FlxErrorKind.invalid, () { parseDomainEnum!FlexVariantType("grid", "variantType"); }));
  assert(domainEnumValues!FlexVisibility == ["private", "public"]);
}
