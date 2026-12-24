/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.situation_automation.presentation.odata.errors;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(SituationAutomationErrorKind kind) pure nothrow {
  final switch (kind) {
  case SituationAutomationErrorKind.invalid:
    return 400;
  case SituationAutomationErrorKind.notFound:
    return 404;
  case SituationAutomationErrorKind.conflict:
    return 409;
  case SituationAutomationErrorKind.ruleViolation:
    return 422;
  case SituationAutomationErrorKind.unauthorized:
    return 401;
  case SituationAutomationErrorKind.forbidden:
    return 403;
  }
}

string codeOf(SituationAutomationErrorKind kind) pure nothrow {
  final switch (kind) {
  case SituationAutomationErrorKind.invalid:
    return "BadRequest";
  case SituationAutomationErrorKind.notFound:
    return "NotFound";
  case SituationAutomationErrorKind.conflict:
    return "Conflict";
  case SituationAutomationErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case SituationAutomationErrorKind.unauthorized:
    return "Unauthorized";
  case SituationAutomationErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(SituationAutomationException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating SituationAutomationException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (SituationAutomationException e)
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

  assert(status(() { translated!int(delegate int() { throw SituationAutomationException.exists("template", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw SituationAutomationException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
