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
module uim.platform.build_code.domain.exceptions.build_code;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum BcdErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class BuildCodeException : Exception {
  BcdErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(BcdErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static BuildCodeException invalid(string key, const string[] args...) {
    return new BuildCodeException(BcdErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("project", "pipeline", …).
  static BuildCodeException notFound(string term, string id) {
    return new BuildCodeException(BcdErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static BuildCodeException conflict(string key, const string[] args...) {
    return new BuildCodeException(BcdErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static BuildCodeException exists(string term, string id) {
    return new BuildCodeException(BcdErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static BuildCodeException ruleViolation(string key, const string[] args...) {
    return new BuildCodeException(BcdErrorKind.ruleViolation, key, args);
  }

  static BuildCodeException unauthorized(string key, const string[] args...) {
    return new BuildCodeException(BcdErrorKind.unauthorized, key, args);
  }

  static BuildCodeException forbidden(string key, const string[] args...) {
    return new BuildCodeException(BcdErrorKind.forbidden, key, args);
  }
}

alias BcdException = BuildCodeException;

/// True if dg throws a BuildCodeException of the kind (test helper).
bool failsWith(BcdErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (BuildCodeException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw BcdException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw BcdException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw BcdException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = BcdException.notFound("project", "beta");
  assert(e.msg == "Project 'beta' not found", e.msg);
  assert(e.localized("de") == "Projekt 'beta' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(BcdErrorKind.notFound, () { throw BcdException.notFound("pipeline", "x"); }));
  assert(!failsWith(BcdErrorKind.conflict, () {}));
  assert(failsWith(BcdErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(BcdErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(BcdErrorKind.invalid, () { requireRange(0, 1, 168, "intervalHours"); }));
}
