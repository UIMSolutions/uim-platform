/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.logistic_management.presentation.odata.errors;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(LgmErrorKind kind) pure nothrow {
  final switch (kind) {
  case LgmErrorKind.invalid:
    return 400;
  case LgmErrorKind.notFound:
    return 404;
  case LgmErrorKind.conflict:
    return 409;
  case LgmErrorKind.ruleViolation:
    return 422;
  case LgmErrorKind.unauthorized:
    return 401;
  case LgmErrorKind.forbidden:
    return 403;
  }
}

string codeOf(LgmErrorKind kind) pure nothrow {
  final switch (kind) {
  case LgmErrorKind.invalid:
    return "BadRequest";
  case LgmErrorKind.notFound:
    return "NotFound";
  case LgmErrorKind.conflict:
    return "Conflict";
  case LgmErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case LgmErrorKind.unauthorized:
    return "Unauthorized";
  case LgmErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(LogisticsException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating LogisticsException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (LogisticsException e)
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

  assert(status(() { translated!int(delegate int() { throw LgmException.exists("change", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw LgmException.forbidden("error.otherUser"); }); }) == 403);
}
