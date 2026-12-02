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
module uim.platform.databricks.domain.exceptions.databricks;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

/// Category of a failure.
enum DbxErrorKind {
  invalid, /// malformed or incomplete input (400)
  notFound, /// a referenced resource does not exist (404)
  conflict, /// uniqueness conflict (409)
  ruleViolation, /// a business rule forbids the operation (422)
  unauthorized, /// missing or wrong credentials (401)
  forbidden /// the caller lacks the scope or does not own the resource (403)
}

class DatabricksException : Exception {
  DbxErrorKind kind;
  string key; /// message key of the catalog
  string[] args; /// arguments; "@<key>" arguments are catalog terms

  this(DbxErrorKind kind, string key, const string[] args, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language ("en", "de"; unknown languages fall back to English).
  string localized(string language) const {
    return renderMessage(language, key, args);
  }

  static DatabricksException invalid(string key, const string[] args...) {
    return new DatabricksException(DbxErrorKind.invalid, key, args);
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("queue", "task", …).
  static DatabricksException notFound(string term, string id) {
    return new DatabricksException(DbxErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static DatabricksException conflict(string key, const string[] args...) {
    return new DatabricksException(DbxErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static DatabricksException exists(string term, string id) {
    return new DatabricksException(DbxErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static DatabricksException ruleViolation(string key, const string[] args...) {
    return new DatabricksException(DbxErrorKind.ruleViolation, key, args);
  }

  static DatabricksException unauthorized(string key, const string[] args...) {
    return new DatabricksException(DbxErrorKind.unauthorized, key, args);
  }

  static DatabricksException forbidden(string key, const string[] args...) {
    return new DatabricksException(DbxErrorKind.forbidden, key, args);
  }
}

alias DbxException = DatabricksException;

/// True if dg throws a DatabricksException of the kind (test helper).
bool failsWith(DbxErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (DatabricksException e)
    return e.kind == kind;
  return false;
}

/// Throw invalid if a required text is empty (field: term key, e.g. "name").
void requireText(string value, string field) {
  if (value.strip.length == 0)
    throw DbxException.invalid("error.required", "@field." ~ field);
}

/// Throw invalid if a text is longer than max characters.
void requireMaxLength(string value, size_t max, string field) {
  if (value.length > max)
    throw DbxException.invalid("error.tooLong", "@field." ~ field, max.to!string);
}

/// Throw invalid if a number is outside [min, max].
void requireRange(long value, long min, long max, string field) {
  if (value < min || value > max)
    throw DbxException.invalid("error.range", "@field." ~ field, min.to!string, max.to!string);
}

///
unittest {
  auto e = DbxException.notFound("cluster", "etl");
  assert(e.msg == "Cluster 'etl' not found", e.msg);
  assert(e.localized("de") == "Cluster 'etl' wurde nicht gefunden", e.localized("de"));
  assert(failsWith(DbxErrorKind.notFound, () { throw DbxException.notFound("job", "x"); }));
  assert(!failsWith(DbxErrorKind.conflict, () {}));
  assert(failsWith(DbxErrorKind.invalid, () { requireText(" ", "name"); }));
  assert(failsWith(DbxErrorKind.invalid, () { requireMaxLength("abc", 2, "name"); }));
  assert(failsWith(DbxErrorKind.invalid, () { requireRange(0, 1, 999, "numWorkers"); }));
}
