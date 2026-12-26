/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException.
module uim.platform.service_manager.presentation.odata.errors;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// HTTP status of an error kind.
int statusOf(ServiceManagerErrorKind kind) pure nothrow {
  final switch (kind) {
  case ServiceManagerErrorKind.invalid:
    return 400;
  case ServiceManagerErrorKind.unauthorized:
    return 401;
  case ServiceManagerErrorKind.forbidden:
    return 403;
  case ServiceManagerErrorKind.notFound:
    return 404;
  case ServiceManagerErrorKind.conflict:
    return 409;
  case ServiceManagerErrorKind.ruleViolation:
    return 422;
  case ServiceManagerErrorKind.gateway:
    return 502;
  }
}

string codeOf(ServiceManagerErrorKind kind) pure nothrow {
  final switch (kind) {
  case ServiceManagerErrorKind.invalid:
    return "BadRequest";
  case ServiceManagerErrorKind.unauthorized:
    return "Unauthorized";
  case ServiceManagerErrorKind.forbidden:
    return "Forbidden";
  case ServiceManagerErrorKind.notFound:
    return "NotFound";
  case ServiceManagerErrorKind.conflict:
    return "Conflict";
  case ServiceManagerErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case ServiceManagerErrorKind.gateway:
    return "BadGateway";
  }
}

/// With the message in the caller's language.
EntitySetException toEntitySetException(ServiceManagerException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating ServiceManagerException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (ServiceManagerException e)
    throw toEntitySetException(e);
  catch (EntitySetException e)
    throw new EntitySetException(e.status, e.code, localizedMessage(e));
}

///
unittest {
  bool caught;
  try
    translated!int(delegate int() { throw ServiceManagerException.ruleViolation("nope"); });
  catch (EntitySetException e)
    caught = e.status == 422 && e.code == "BusinessRuleViolation";
  assert(caught);
}
