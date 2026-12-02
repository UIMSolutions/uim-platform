/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.responsibility.presentation.odata.errors;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(RspErrorKind kind) pure nothrow {
  final switch (kind) {
  case RspErrorKind.invalid:
    return 400;
  case RspErrorKind.notFound:
    return 404;
  case RspErrorKind.conflict:
    return 409;
  case RspErrorKind.ruleViolation:
    return 422;
  case RspErrorKind.unauthorized:
    return 401;
  case RspErrorKind.forbidden:
    return 403;
  }
}

string codeOf(RspErrorKind kind) pure nothrow {
  final switch (kind) {
  case RspErrorKind.invalid:
    return "BadRequest";
  case RspErrorKind.notFound:
    return "NotFound";
  case RspErrorKind.conflict:
    return "Conflict";
  case RspErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case RspErrorKind.unauthorized:
    return "Unauthorized";
  case RspErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(ResponsibilityException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating ResponsibilityException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (ResponsibilityException e)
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

  assert(status(() { translated!int(delegate int() { throw RspException.exists("change", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw RspException.forbidden("error.otherUser"); }); }) == 403);
}
