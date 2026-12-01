/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.print.presentation.odata.errors;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(PrtErrorKind kind) pure nothrow {
  final switch (kind) {
  case PrtErrorKind.invalid:
    return 400;
  case PrtErrorKind.notFound:
    return 404;
  case PrtErrorKind.conflict:
    return 409;
  case PrtErrorKind.ruleViolation:
    return 422;
  case PrtErrorKind.unauthorized:
    return 401;
  case PrtErrorKind.forbidden:
    return 403;
  }
}

string codeOf(PrtErrorKind kind) pure nothrow {
  final switch (kind) {
  case PrtErrorKind.invalid:
    return "BadRequest";
  case PrtErrorKind.notFound:
    return "NotFound";
  case PrtErrorKind.conflict:
    return "Conflict";
  case PrtErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case PrtErrorKind.unauthorized:
    return "Unauthorized";
  case PrtErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(PrintException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating PrintException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (PrintException e)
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

  assert(status(() { translated!int(delegate int() { throw PrtException.exists("change", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw PrtException.forbidden("error.otherUser"); }); }) == 403);
}
