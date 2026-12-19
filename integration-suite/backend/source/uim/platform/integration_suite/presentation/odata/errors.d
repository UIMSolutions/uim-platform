/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.integration_suite.presentation.odata.errors;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(IsuErrorKind kind) pure nothrow {
  final switch (kind) {
  case IsuErrorKind.invalid:
    return 400;
  case IsuErrorKind.notFound:
    return 404;
  case IsuErrorKind.conflict:
    return 409;
  case IsuErrorKind.ruleViolation:
    return 422;
  case IsuErrorKind.unauthorized:
    return 401;
  case IsuErrorKind.forbidden:
    return 403;
  }
}

string codeOf(IsuErrorKind kind) pure nothrow {
  final switch (kind) {
  case IsuErrorKind.invalid:
    return "BadRequest";
  case IsuErrorKind.notFound:
    return "NotFound";
  case IsuErrorKind.conflict:
    return "Conflict";
  case IsuErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case IsuErrorKind.unauthorized:
    return "Unauthorized";
  case IsuErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(IntegrationSuiteException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating IntegrationSuiteException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (IntegrationSuiteException e)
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

  assert(status(() { translated!int(delegate int() { throw IsuException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw IsuException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
