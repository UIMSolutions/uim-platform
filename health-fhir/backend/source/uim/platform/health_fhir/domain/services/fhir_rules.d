/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules of the FHIR R4 data types: ids, dates and date-times of any
/// precision, periods and decimals.
module uim.platform.health_fhir.domain.services.fhir_rules;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// [low, high): the time span a FHIR date or date-time covers (std time).
struct FhirInterval {
  long low;
  long high;
}

/// FHIR id: 1-64 of [A-Za-z0-9.-].
bool isValidFhirId(string id) pure {
  return id.length >= 1 && id.length <= 64 && id.all!(c => (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
    || (c >= '0' && c <= '9') || c == '-' || c == '.');
}

void requireFhirId(string id) {
  if (!isValidFhirId(id))
    throw HealthFhirException.invalid("error.fhirId", id);
}

/// YYYY, YYYY-MM, YYYY-MM-DD or YYYY-MM-DDThh:mm:ss[.fff](Z|±hh:mm); false if it is none of them.
bool parseFhirTime(string text, out FhirInterval interval) @trusted {
  static bool shaped(string s, string shape) {
    if (s.length != shape.length)
      return false;
    foreach (i, c; shape)
      if (c == '9' ? (s[i] < '0' || s[i] > '9') : s[i] != c)
        return false;
    return true;
  }

  try {
    if (shaped(text, "9999")) {
      auto y = text.to!int;
      interval = FhirInterval(SysTime(Date(y, 1, 1), UTC()).stdTime, SysTime(Date(y + 1, 1, 1), UTC()).stdTime);
      return y > 0;
    }
    if (shaped(text, "9999-99")) {
      auto first = Date.fromISOExtString(text ~ "-01");
      auto next = first;
      next.add!"months"(1);
      interval = FhirInterval(SysTime(first, UTC()).stdTime, SysTime(next, UTC()).stdTime);
      return true;
    }
    if (shaped(text, "9999-99-99")) {
      auto low = SysTime(Date.fromISOExtString(text), UTC()).stdTime;
      interval = FhirInterval(low, low + hnsecsPerDayL);
      return true;
    }
    if (text.length < 20 || !shaped(text[0 .. 19], "9999-99-99T99:99:99"))
      return false;
    if (text[$ - 1] != 'Z' && !shaped(text[$ - 6 .. $], "+99:99") && !shaped(text[$ - 6 .. $], "-99:99"))
      return false; // a time needs a time zone
    auto low = SysTime.fromISOExtString(text).toUTC.stdTime;
    interval = FhirInterval(low, low + (text.canFind('.') ? 10_000 : hnsecsPerSecondL));
    return true;
  } catch (Exception) {
    return false;
  }
}

/// Start of a FHIR time (0 for "" or an unreadable one).
long fhirTimeStart(string text) {
  FhirInterval i;
  return parseFhirTime(text, i) ? i.low : 0;
}

/// "" or a FHIR date (no time).
void requireFhirDate(string text, string field) {
  FhirInterval i;
  if (text.length && (text.length > 10 || !parseFhirTime(text, i)))
    throw HealthFhirException.invalid("error.fhirDate", "@field." ~ field, text);
}

/// "" or a FHIR dateTime.
void requireFhirDateTime(string text, string field) {
  FhirInterval i;
  if (text.length && !parseFhirTime(text, i))
    throw HealthFhirException.invalid("error.fhirDateTime", "@field." ~ field, text);
}

/// The end must not lie before the start (as far as the precision tells).
void requirePeriod(string start, string end) {
  FhirInterval s, e;
  if (start.length && end.length && parseFhirTime(start, s) && parseFhirTime(end, e) && e.high <= s.low)
    throw HealthFhirException.invalid("error.period", start, end);
}

/// "" or a decimal number ("7.40"); the text is kept as given.
bool isDecimal(string text) pure {
  auto t = text.length && text[0] == '-' ? text[1 .. $] : text;
  auto dot = t.indexOf('.');
  auto whole = dot < 0 ? t : t[0 .. dot];
  static bool digits(string s) pure {
    return s.length > 0 && s.length <= 18 && s.all!(c => c >= '0' && c <= '9');
  }

  return digits(whole) && (dot < 0 || digits(t[dot + 1 .. $]));
}

void requireDecimal(string text, string field) {
  if (text.length && !isDecimal(text))
    throw HealthFhirException.invalid("error.decimal", "@field." ~ field, text);
}

/// Longest text attribute of a resource.
enum size_t maxAttributeLength = 4000;

/// Every text attribute has a sane length (the FHIR document has its own limit).
void requireTextLengths(E)(const E e) {
  import std.traits : FieldNameTuple;

  static foreach (name; FieldNameTuple!E)
    static if (is(typeof(__traits(getMember, E.init, name)) == string) && name != "content")
      requireMaxLength(__traits(getMember, e, name), maxAttributeLength, name);
}

///
unittest {
  FhirInterval i;
  assert(isValidFhirId("a-1.B") && !isValidFhirId("a_b") && !isValidFhirId(""));
  assert(parseFhirTime("1984", i) && i.high > i.low && parseFhirTime("1984-02", i) && parseFhirTime("1984-02-29", i));
  assert(parseFhirTime("2026-01-02T03:04:05+02:00", i) && isoTimeText(i.low) == "2026-01-02T01:04:05Z");
  assert(parseFhirTime("2026-01-02T03:04:05.123Z", i));
  foreach (bad; ["", "84", "1983-02-29", "2026-13", "2026-01-02T03:04:05", "2026-01-02T03:04Z", "yesterday", "2026-1-2"])
    assert(!parseFhirTime(bad, i), bad);
  assert(isDecimal("-0.5") && isDecimal("140") && !isDecimal("1,5") && !isDecimal(".5") && !isDecimal("1e3") && !isDecimal(""));
  requirePeriod("2026-01-02", "2026-01-02T08:00:00Z");
  assert(failsWith(HealthFhirErrorKind.invalid, () { requirePeriod("2026-01-02", "2026-01-01"); }));
  assert(failsWith(HealthFhirErrorKind.invalid, () { requireFhirDate("2026-01-02T03:04:05Z", "birthDate"); }));
}
