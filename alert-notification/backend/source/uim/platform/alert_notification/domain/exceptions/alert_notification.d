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
module uim.platform.alert_notification.domain.exceptions.alert_notification;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum AnsErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class AlertNotificationException : Exception {
  AnsErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(AnsErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static AlertNotificationException invalid(string key, const string[] args...) {
    return new AlertNotificationException(AnsErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("plan", "instance", …).
  static AlertNotificationException notFound(string term, string id) {
    return new AlertNotificationException(AnsErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static AlertNotificationException conflict(string key, const string[] args...) {
    return new AlertNotificationException(AnsErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static AlertNotificationException exists(string term, string id) {
    return new AlertNotificationException(AnsErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static AlertNotificationException ruleViolation(string key, const string[] args...) {
    return new AlertNotificationException(AnsErrorKind.ruleViolation, key, args);
  }

  static AlertNotificationException unauthorized(string key, const string[] args...) {
    return new AlertNotificationException(AnsErrorKind.unauthorized, key, args);
  }

  static AlertNotificationException forbidden(string key, const string[] args...) {
    return new AlertNotificationException(AnsErrorKind.forbidden, key, args);
  }
}

alias AnsException = AlertNotificationException;

/// True if dg throws a AlertNotificationException of the kind (test helper).
bool failsWith(AnsErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (AlertNotificationException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw AnsException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw AnsException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw AnsException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = AnsException.notFound("instance", "cache");
  assert(e.msg == "Service instance 'cache' not found", e.msg);
  assert(e.localized("de") == "Service-Instanz 'cache' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(AnsErrorKind.notFound, () { throw AnsException.notFound("backup", "x"); }));
  assert(!failsWith(AnsErrorKind.conflict, () {}));
  assert(failsWith(AnsErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(AnsErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(AnsErrorKind.invalid, () { requireRange(0, 1, 999, "memoryMb"); }));
}
