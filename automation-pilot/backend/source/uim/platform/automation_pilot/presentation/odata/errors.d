/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.automation_pilot.presentation.odata.errors;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(AplErrorKind kind) pure nothrow {
  final switch (kind) {
  case AplErrorKind.invalid:
    return 400;
  case AplErrorKind.notFound:
    return 404;
  case AplErrorKind.conflict:
    return 409;
  case AplErrorKind.ruleViolation:
    return 422;
  case AplErrorKind.unauthorized:
    return 401;
  case AplErrorKind.forbidden:
    return 403;
  }
}

string codeOf(AplErrorKind kind) pure nothrow {
  final switch (kind) {
  case AplErrorKind.invalid:
    return "BadRequest";
  case AplErrorKind.notFound:
    return "NotFound";
  case AplErrorKind.conflict:
    return "Conflict";
  case AplErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case AplErrorKind.unauthorized:
    return "Unauthorized";
  case AplErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(AutomationPilotException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating AutomationPilotException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (AutomationPilotException e)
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

  assert(status(() { translated!int(delegate int() { throw AplException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw AplException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
