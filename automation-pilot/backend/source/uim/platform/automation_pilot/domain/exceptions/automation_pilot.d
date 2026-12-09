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
module uim.platform.automation_pilot.domain.exceptions.automation_pilot;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum AplErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class AutomationPilotException : Exception {
  AplErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(AplErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static AutomationPilotException invalid(string key, const string[] args...) {
    return new AutomationPilotException(AplErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("command", "execution", …).
  static AutomationPilotException notFound(string term, string id) {
    return new AutomationPilotException(AplErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static AutomationPilotException conflict(string key, const string[] args...) {
    return new AutomationPilotException(AplErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static AutomationPilotException exists(string term, string id) {
    return new AutomationPilotException(AplErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static AutomationPilotException ruleViolation(string key, const string[] args...) {
    return new AutomationPilotException(AplErrorKind.ruleViolation, key, args);
  }

  static AutomationPilotException unauthorized(string key, const string[] args...) {
    return new AutomationPilotException(AplErrorKind.unauthorized, key, args);
  }

  static AutomationPilotException forbidden(string key, const string[] args...) {
    return new AutomationPilotException(AplErrorKind.forbidden, key, args);
  }
}

alias AplException = AutomationPilotException;

/// True if dg throws a AutomationPilotException of the kind (test helper).
bool failsWith(AplErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (AutomationPilotException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw AplException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw AplException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw AplException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = AplException.notFound("command", "restart-app");
  assert(e.msg == "Command 'restart-app' not found", e.msg);
  assert(e.localized("de") == "Befehl 'restart-app' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(AplErrorKind.notFound, () { throw AplException.notFound("execution", "x"); }));
  assert(!failsWith(AplErrorKind.conflict, () {}));
  assert(failsWith(AplErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(AplErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(AplErrorKind.invalid, () { requireRange(0, 1, 3600, "timeoutSeconds"); }));
}
