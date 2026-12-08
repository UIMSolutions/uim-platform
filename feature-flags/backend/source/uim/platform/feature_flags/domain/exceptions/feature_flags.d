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
module uim.platform.feature_flags.domain.exceptions.feature_flags;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum FflErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class FeatureFlagsException : Exception {
  FflErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(FflErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static FeatureFlagsException invalid(string key, const string[] args...) {
    return new FeatureFlagsException(FflErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("condition", "action", …).
  static FeatureFlagsException notFound(string term, string id) {
    return new FeatureFlagsException(FflErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static FeatureFlagsException conflict(string key, const string[] args...) {
    return new FeatureFlagsException(FflErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static FeatureFlagsException exists(string term, string id) {
    return new FeatureFlagsException(FflErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static FeatureFlagsException ruleViolation(string key, const string[] args...) {
    return new FeatureFlagsException(FflErrorKind.ruleViolation, key, args);
  }

  static FeatureFlagsException unauthorized(string key, const string[] args...) {
    return new FeatureFlagsException(FflErrorKind.unauthorized, key, args);
  }

  static FeatureFlagsException forbidden(string key, const string[] args...) {
    return new FeatureFlagsException(FflErrorKind.forbidden, key, args);
  }
}

alias FflException = FeatureFlagsException;

/// True if dg throws a FeatureFlagsException of the kind (test helper).
bool failsWith(FflErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (FeatureFlagsException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw FflException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw FflException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw FflException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = FflException.notFound("subscription", "ops");
  assert(e.msg == "Subscription 'ops' not found", e.msg);
  assert(e.localized("de") == "Abonnement 'ops' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(FflErrorKind.notFound, () { throw FflException.notFound("event", "x"); }));
  assert(!failsWith(FflErrorKind.conflict, () {}));
  assert(failsWith(FflErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(FflErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(FflErrorKind.invalid, () { requireRange(0, 1, 999, "eventType"); }));
}
