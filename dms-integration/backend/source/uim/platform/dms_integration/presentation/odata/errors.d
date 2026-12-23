/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.dms_integration.presentation.odata.errors;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(DmsErrorKind kind) pure nothrow {
  final switch (kind) {
  case DmsErrorKind.invalid:
    return 400;
  case DmsErrorKind.notFound:
    return 404;
  case DmsErrorKind.conflict:
    return 409;
  case DmsErrorKind.ruleViolation:
    return 422;
  case DmsErrorKind.unauthorized:
    return 401;
  case DmsErrorKind.forbidden:
    return 403;
  }
}

string codeOf(DmsErrorKind kind) pure nothrow {
  final switch (kind) {
  case DmsErrorKind.invalid:
    return "BadRequest";
  case DmsErrorKind.notFound:
    return "NotFound";
  case DmsErrorKind.conflict:
    return "Conflict";
  case DmsErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case DmsErrorKind.unauthorized:
    return "Unauthorized";
  case DmsErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(DmsException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating DmsException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (DmsException e)
    throw toEntitySetException(e);
  catch (EntitySetException e)
    throw new EntitySetException(e.status, e.code, localizedMessage(e));
}

///
unittest {
  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  assert(status(() { translated!int(delegate int() { throw DmsException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw DmsException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
