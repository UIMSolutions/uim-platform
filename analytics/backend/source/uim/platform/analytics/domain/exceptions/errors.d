/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business exceptions. An exception carries a message key and arguments of
/// the catalog (domain.exceptions.messages); `msg` is the English text, the
/// driving adapters render it in the language of the caller (localized) and
/// translate the kind into their protocol (HTTP status, OData error, CLI exit
/// code, GUI dialog).
module uim.platform.analytics.domain.exceptions.errors;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum AnalyticsErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class AnalyticsException : Exception {
  AnalyticsErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(AnalyticsErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static AnalyticsException invalid(string key, const string[] args...) {
    return new AnalyticsException(AnalyticsErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("asset", "connection", …).
  static AnalyticsException notFound(string term, string id) {
    return new AnalyticsException(AnalyticsErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static AnalyticsException conflict(string key, const string[] args...) {
    return new AnalyticsException(AnalyticsErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static AnalyticsException exists(string term, string id) {
    return new AnalyticsException(AnalyticsErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static AnalyticsException ruleViolation(string key, const string[] args...) {
    return new AnalyticsException(AnalyticsErrorKind.ruleViolation, key, args);
  }

  static AnalyticsException unauthorized(string key, const string[] args...) {
    return new AnalyticsException(AnalyticsErrorKind.unauthorized, key, args);
  }

  static AnalyticsException forbidden(string key, const string[] args...) {
    return new AnalyticsException(AnalyticsErrorKind.forbidden, key, args);
  }
}


/// True if dg throws a AnalyticsException of the kind (test helper).
bool failsWith(AnalyticsErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (AnalyticsException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw AnalyticsException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw AnalyticsException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw AnalyticsException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = AnalyticsException.notFound("asset", "beta");
  assert(e.msg == "Asset 'beta' not found", e.msg);
  assert(e.localized("de") == "Asset 'beta' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(AnalyticsErrorKind.notFound, () { throw AnalyticsException.notFound("connection", "x"); }));
  assert(!failsWith(AnalyticsErrorKind.conflict, () {}));
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(AnalyticsErrorKind.invalid, () { requireRange(0, 1, 168, "maxAssets"); }));
}
