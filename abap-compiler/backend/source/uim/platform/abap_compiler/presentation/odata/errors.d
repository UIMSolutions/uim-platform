/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.abap_compiler.presentation.odata.errors;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(AbapErrorKind kind) pure nothrow {
  final switch (kind) {
  case AbapErrorKind.invalid:
    return 400;
  case AbapErrorKind.notFound:
    return 404;
  case AbapErrorKind.conflict:
    return 409;
  case AbapErrorKind.ruleViolation:
    return 422;
  case AbapErrorKind.unauthorized:
    return 401;
  case AbapErrorKind.forbidden:
    return 403;
  }
}

string codeOf(AbapErrorKind kind) pure nothrow {
  final switch (kind) {
  case AbapErrorKind.invalid:
    return "BadRequest";
  case AbapErrorKind.notFound:
    return "NotFound";
  case AbapErrorKind.conflict:
    return "Conflict";
  case AbapErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case AbapErrorKind.unauthorized:
    return "Unauthorized";
  case AbapErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(AbapException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating AbapException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (AbapException e)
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

  assert(status(() { translated!int(delegate int() { throw AbapException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw AbapException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
