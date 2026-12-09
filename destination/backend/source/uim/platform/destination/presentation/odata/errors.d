/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.destination.presentation.odata.errors;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(DstErrorKind kind) pure nothrow {
  final switch (kind) {
  case DstErrorKind.invalid:
    return 400;
  case DstErrorKind.notFound:
    return 404;
  case DstErrorKind.conflict:
    return 409;
  case DstErrorKind.ruleViolation:
    return 422;
  case DstErrorKind.unauthorized:
    return 401;
  case DstErrorKind.forbidden:
    return 403;
  }
}

string codeOf(DstErrorKind kind) pure nothrow {
  final switch (kind) {
  case DstErrorKind.invalid:
    return "BadRequest";
  case DstErrorKind.notFound:
    return "NotFound";
  case DstErrorKind.conflict:
    return "Conflict";
  case DstErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case DstErrorKind.unauthorized:
    return "Unauthorized";
  case DstErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(DestinationException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating DestinationException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (DestinationException e)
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

  assert(status(() { translated!int(delegate int() { throw DstException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw DstException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
