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
module uim.platform.integration_suite.domain.exceptions.integration_suite;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum IsuErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class IntegrationSuiteException : Exception {
  IsuErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(IsuErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static IntegrationSuiteException invalid(string key, const string[] args...) {
    return new IntegrationSuiteException(IsuErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("package", "flow", …).
  static IntegrationSuiteException notFound(string term, string id) {
    return new IntegrationSuiteException(IsuErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static IntegrationSuiteException conflict(string key, const string[] args...) {
    return new IntegrationSuiteException(IsuErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static IntegrationSuiteException exists(string term, string id) {
    return new IntegrationSuiteException(IsuErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static IntegrationSuiteException ruleViolation(string key, const string[] args...) {
    return new IntegrationSuiteException(IsuErrorKind.ruleViolation, key, args);
  }

  static IntegrationSuiteException unauthorized(string key, const string[] args...) {
    return new IntegrationSuiteException(IsuErrorKind.unauthorized, key, args);
  }

  static IntegrationSuiteException forbidden(string key, const string[] args...) {
    return new IntegrationSuiteException(IsuErrorKind.forbidden, key, args);
  }
}

alias IsuException = IntegrationSuiteException;

/// True if dg throws a IntegrationSuiteException of the kind (test helper).
bool failsWith(IsuErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (IntegrationSuiteException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw IsuException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw IsuException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw IsuException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = IsuException.notFound("package", "o2c");
  assert(e.msg == "Integration package 'o2c' not found", e.msg);
  assert(e.localized("de") == "Integrationspaket 'o2c' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(IsuErrorKind.notFound, () { throw IsuException.notFound("flow", "x"); }));
  assert(!failsWith(IsuErrorKind.conflict, () {}));
  assert(failsWith(IsuErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(IsuErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(IsuErrorKind.invalid, () { requireRange(0, 1, 3600, "timeoutSeconds"); }));
}
