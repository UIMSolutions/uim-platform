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
module uim.platform.ui_flexibility.domain.exceptions.flexibility;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum FlxErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope for this layer / resource (403)
}

class FlexibilityException : Exception {
  FlxErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(FlxErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static FlexibilityException invalid(string key, const string[] args...) {
    return new FlexibilityException(FlxErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("application", "change", …).
  static FlexibilityException notFound(string term, string id) {
    return new FlexibilityException(FlxErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static FlexibilityException conflict(string key, const string[] args...) {
    return new FlexibilityException(FlxErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static FlexibilityException exists(string term, string id) {
    return new FlexibilityException(FlxErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static FlexibilityException ruleViolation(string key, const string[] args...) {
    return new FlexibilityException(FlxErrorKind.ruleViolation, key, args);
  }

  static FlexibilityException unauthorized(string key, const string[] args...) {
    return new FlexibilityException(FlxErrorKind.unauthorized, key, args);
  }

  static FlexibilityException forbidden(string key, const string[] args...) {
    return new FlexibilityException(FlxErrorKind.forbidden, key, args);
  }
}

alias FlxException = FlexibilityException;

/// True if dg throws a FlexibilityException of the kind (test helper).
bool failsWith(FlxErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (FlexibilityException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw FlxException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw FlxException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw FlxException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = FlxException.notFound("application", "sales");
  assert(e.msg == "Application 'sales' not found", e.msg);
  assert(e.localized("de") == "Anwendung 'sales' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(FlxErrorKind.notFound, () { throw FlxException.notFound("change", "x"); }));
  assert(!failsWith(FlxErrorKind.conflict, () {}));
  assert(failsWith(FlxErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(FlxErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(FlxErrorKind.invalid, () { requireRange(0, 1, 10, "versionNumber"); }));
}
