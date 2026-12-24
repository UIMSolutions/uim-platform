/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.solution_lifecycle.presentation.odata.errors;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(SolutionLifecycleErrorKind kind) pure nothrow {
  final switch (kind) {
  case SolutionLifecycleErrorKind.invalid:
    return 400;
  case SolutionLifecycleErrorKind.notFound:
    return 404;
  case SolutionLifecycleErrorKind.conflict:
    return 409;
  case SolutionLifecycleErrorKind.ruleViolation:
    return 422;
  case SolutionLifecycleErrorKind.unauthorized:
    return 401;
  case SolutionLifecycleErrorKind.forbidden:
    return 403;
  }
}

string codeOf(SolutionLifecycleErrorKind kind) pure nothrow {
  final switch (kind) {
  case SolutionLifecycleErrorKind.invalid:
    return "BadRequest";
  case SolutionLifecycleErrorKind.notFound:
    return "NotFound";
  case SolutionLifecycleErrorKind.conflict:
    return "Conflict";
  case SolutionLifecycleErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case SolutionLifecycleErrorKind.unauthorized:
    return "Unauthorized";
  case SolutionLifecycleErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(SolutionLifecycleException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating SolutionLifecycleException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (SolutionLifecycleException e)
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

  assert(status(() { translated!int(delegate int() { throw SolutionLifecycleException.exists("template", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw SolutionLifecycleException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
