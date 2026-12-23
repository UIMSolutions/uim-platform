/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.build_apps.presentation.odata.errors;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(BuildAppsErrorKind kind) pure nothrow {
  final switch (kind) {
  case BuildAppsErrorKind.invalid:
    return 400;
  case BuildAppsErrorKind.notFound:
    return 404;
  case BuildAppsErrorKind.conflict:
    return 409;
  case BuildAppsErrorKind.ruleViolation:
    return 422;
  case BuildAppsErrorKind.unauthorized:
    return 401;
  case BuildAppsErrorKind.forbidden:
    return 403;
  }
}

string codeOf(BuildAppsErrorKind kind) pure nothrow {
  final switch (kind) {
  case BuildAppsErrorKind.invalid:
    return "BadRequest";
  case BuildAppsErrorKind.notFound:
    return "NotFound";
  case BuildAppsErrorKind.conflict:
    return "Conflict";
  case BuildAppsErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case BuildAppsErrorKind.unauthorized:
    return "Unauthorized";
  case BuildAppsErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(BuildAppsException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating BuildAppsException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (BuildAppsException e)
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

  assert(status(() { translated!int(delegate int() { throw BuildAppsException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw BuildAppsException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
