/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.feature_flags.presentation.odata.errors;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(FflErrorKind kind) pure nothrow {
  final switch (kind) {
  case FflErrorKind.invalid:
    return 400;
  case FflErrorKind.notFound:
    return 404;
  case FflErrorKind.conflict:
    return 409;
  case FflErrorKind.ruleViolation:
    return 422;
  case FflErrorKind.unauthorized:
    return 401;
  case FflErrorKind.forbidden:
    return 403;
  }
}

string codeOf(FflErrorKind kind) pure nothrow {
  final switch (kind) {
  case FflErrorKind.invalid:
    return "BadRequest";
  case FflErrorKind.notFound:
    return "NotFound";
  case FflErrorKind.conflict:
    return "Conflict";
  case FflErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case FflErrorKind.unauthorized:
    return "Unauthorized";
  case FflErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(FeatureFlagsException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating FeatureFlagsException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (FeatureFlagsException e)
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

  assert(status(() { translated!int(delegate int() { throw FflException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw FflException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
