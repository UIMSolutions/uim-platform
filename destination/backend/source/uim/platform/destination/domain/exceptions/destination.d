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
module uim.platform.destination.domain.exceptions.destination;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum DstErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class DestinationException : Exception {
  DstErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(DstErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static DestinationException invalid(string key, const string[] args...) {
    return new DestinationException(DstErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("destination", "certificate", …).
  static DestinationException notFound(string term, string id) {
    return new DestinationException(DstErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static DestinationException conflict(string key, const string[] args...) {
    return new DestinationException(DstErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static DestinationException exists(string term, string id) {
    return new DestinationException(DstErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static DestinationException ruleViolation(string key, const string[] args...) {
    return new DestinationException(DstErrorKind.ruleViolation, key, args);
  }

  static DestinationException unauthorized(string key, const string[] args...) {
    return new DestinationException(DstErrorKind.unauthorized, key, args);
  }

  static DestinationException forbidden(string key, const string[] args...) {
    return new DestinationException(DstErrorKind.forbidden, key, args);
  }
}

alias DstException = DestinationException;

/// True if dg throws a DestinationException of the kind (test helper).
bool failsWith(DstErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (DestinationException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw DstException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw DstException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw DstException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = DstException.notFound("destination", "beta");
  assert(e.msg == "Destination 'beta' not found", e.msg);
  assert(e.localized("de") == "Destination 'beta' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(DstErrorKind.notFound, () { throw DstException.notFound("certificate", "x"); }));
  assert(!failsWith(DstErrorKind.conflict, () {}));
  assert(failsWith(DstErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(DstErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(DstErrorKind.invalid, () { requireRange(0, 1, 168, "maxDestinations"); }));
}
