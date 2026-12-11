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
module uim.platform.customer_identity.domain.exceptions.automation_pilot;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum CidErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class CustomerIdentityException : Exception {
  CidErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(CidErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static CustomerIdentityException invalid(string key, const string[] args...) {
    return new CustomerIdentityException(CidErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("command", "execution", …).
  static CustomerIdentityException notFound(string term, string id) {
    return new CustomerIdentityException(CidErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static CustomerIdentityException conflict(string key, const string[] args...) {
    return new CustomerIdentityException(CidErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static CustomerIdentityException exists(string term, string id) {
    return new CustomerIdentityException(CidErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static CustomerIdentityException ruleViolation(string key, const string[] args...) {
    return new CustomerIdentityException(CidErrorKind.ruleViolation, key, args);
  }

  static CustomerIdentityException unauthorized(string key, const string[] args...) {
    return new CustomerIdentityException(CidErrorKind.unauthorized, key, args);
  }

  static CustomerIdentityException forbidden(string key, const string[] args...) {
    return new CustomerIdentityException(CidErrorKind.forbidden, key, args);
  }
}

alias CidException = CustomerIdentityException;

/// True if dg throws a CustomerIdentityException of the kind (test helper).
bool failsWith(CidErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (CustomerIdentityException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw CidException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw CidException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw CidException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = CidException.notFound("command", "restart-app");
  assert(e.msg == "Command 'restart-app' not found", e.msg);
  assert(e.localized("de") == "Befehl 'restart-app' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(CidErrorKind.notFound, () { throw CidException.notFound("execution", "x"); }));
  assert(!failsWith(CidErrorKind.conflict, () {}));
  assert(failsWith(CidErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(CidErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(CidErrorKind.invalid, () { requireRange(0, 1, 3600, "timeoutSeconds"); }));
}
