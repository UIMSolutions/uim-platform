/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business exceptions. Driving adapters translate the kind into their
/// protocol (HTTP status, CLI exit code, GUI dialog).
module uim.platform.service_manager.domain.exceptions.service_manager;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Category of a business failure.
enum ServiceManagerErrorKind {
  invalid, /// malformed or incomplete input
  notFound, /// a referenced resource does not exist
  conflict, /// uniqueness or concurrent state conflict
  ruleViolation, /// a business rule forbids the operation
  gateway, /// an external system (service broker) failed
  unauthorized, /// missing or wrong credentials
  forbidden /// the caller lacks a scope
}

/// A failure with a message key and arguments of the catalog
/// (domain.exceptions.messages). `msg` is the English text; adapters render
/// it in the language of the caller with localized(). A plain English text
/// may be used in place of a key; it is translated by its pattern.
class ServiceManagerException : Exception {
  ServiceManagerErrorKind kind;
  string key; /// message key, or the English text itself
  string[] args; /// "@<key>" arguments are catalog terms

  this(ServiceManagerErrorKind kind, string key, const string[] args = null, string file = __FILE__, size_t line = __LINE__) {
    super(renderMessage("en", key, args), file, line);
    this.kind = kind;
    this.key = key;
    this.args = args.dup;
  }

  /// The message in a language (unknown languages fall back to English).
  string localized(string language) const {
    return hasMessage(key) ? renderMessage(language, key, args) : translateText(msg, language);
  }

  static ServiceManagerException invalid(string key, const string[] args...) {
    return new ServiceManagerException(ServiceManagerErrorKind.invalid, key, args);
  }

  static ServiceManagerException notFound(string what) {
    return new ServiceManagerException(ServiceManagerErrorKind.notFound, what ~ " not found");
  }

  /// "<Term> '<id>' not found" — term: catalog term key ("user", "role", …).
  static ServiceManagerException notFound(string term, string id) {
    return new ServiceManagerException(ServiceManagerErrorKind.notFound, "error.notFound", ["@term." ~ term, id]);
  }

  static ServiceManagerException conflict(string key, const string[] args...) {
    return new ServiceManagerException(ServiceManagerErrorKind.conflict, key, args);
  }

  /// "<Term> '<id>' already exists"
  static ServiceManagerException exists(string term, string id) {
    return new ServiceManagerException(ServiceManagerErrorKind.conflict, "error.exists", ["@term." ~ term, id]);
  }

  static ServiceManagerException ruleViolation(string key, const string[] args...) {
    return new ServiceManagerException(ServiceManagerErrorKind.ruleViolation, key, args);
  }

  static ServiceManagerException gateway(string msg) {
    return new ServiceManagerException(ServiceManagerErrorKind.gateway, msg);
  }

  static ServiceManagerException unauthorized(string key, const string[] args...) {
    return new ServiceManagerException(ServiceManagerErrorKind.unauthorized, key, args);
  }

  static ServiceManagerException forbidden(string key, const string[] args...) {
    return new ServiceManagerException(ServiceManagerErrorKind.forbidden, key, args);
  }
}

/// Kind of the failure thrown by dg, or ServiceManagerErrorKind.init with
/// `thrown == false` if dg completed (test helper).
bool failsWith(ServiceManagerErrorKind kind, scope void delegate() @safe dg) {
  try
    dg();
  catch (ServiceManagerException e)
    return e.kind == kind;
  return false;
}

///
unittest {
  assert(failsWith(ServiceManagerErrorKind.notFound, () { throw ServiceManagerException.notFound("Broker 'x'"); }));
  assert(!failsWith(ServiceManagerErrorKind.conflict, () {}));
  assert(ServiceManagerException.notFound("Broker 'x'").msg == "Broker 'x' not found");
  auto e = ServiceManagerException.notFound("role", "ops");
  assert(e.msg == "Role 'ops' not found" && e.localized("de") == "Rolle 'ops' wurde nicht gefunden");
}
