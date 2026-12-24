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
module uim.platform.situation_automation.domain.exceptions.errors;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum SituationAutomationErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class SituationAutomationException : Exception {
  SituationAutomationErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(SituationAutomationErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static SituationAutomationException invalid(string key, const string[] args...) {
    return new SituationAutomationException(SituationAutomationErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("template", "situation", …).
  static SituationAutomationException notFound(string term, string id) {
    return new SituationAutomationException(SituationAutomationErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static SituationAutomationException conflict(string key, const string[] args...) {
    return new SituationAutomationException(SituationAutomationErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static SituationAutomationException exists(string term, string id) {
    return new SituationAutomationException(SituationAutomationErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static SituationAutomationException ruleViolation(string key, const string[] args...) {
    return new SituationAutomationException(SituationAutomationErrorKind.ruleViolation, key, args);
  }

  static SituationAutomationException unauthorized(string key, const string[] args...) {
    return new SituationAutomationException(SituationAutomationErrorKind.unauthorized, key, args);
  }

  static SituationAutomationException forbidden(string key, const string[] args...) {
    return new SituationAutomationException(SituationAutomationErrorKind.forbidden, key, args);
  }
}


/// True if dg throws a SituationAutomationException of the kind (test helper).
bool failsWith(SituationAutomationErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (SituationAutomationException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw SituationAutomationException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw SituationAutomationException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw SituationAutomationException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = SituationAutomationException.notFound("situation", "beta");
  assert(e.msg == "Situation 'beta' not found", e.msg);
  assert(e.localized("de") == "Situation 'beta' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(SituationAutomationErrorKind.notFound, () { throw SituationAutomationException.notFound("automationRule", "x"); }));
  assert(!failsWith(SituationAutomationErrorKind.conflict, () {}));
  assert(failsWith(SituationAutomationErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(SituationAutomationErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(SituationAutomationErrorKind.invalid, () { requireRange(0, 1, 168, "maxUsers"); }));
}
