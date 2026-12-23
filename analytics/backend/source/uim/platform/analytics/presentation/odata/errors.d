/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.analytics.presentation.odata.errors;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(AnalyticsErrorKind kind) pure nothrow {
  final switch (kind) {
  case AnalyticsErrorKind.invalid:
    return 400;
  case AnalyticsErrorKind.notFound:
    return 404;
  case AnalyticsErrorKind.conflict:
    return 409;
  case AnalyticsErrorKind.ruleViolation:
    return 422;
  case AnalyticsErrorKind.unauthorized:
    return 401;
  case AnalyticsErrorKind.forbidden:
    return 403;
  }
}

string codeOf(AnalyticsErrorKind kind) pure nothrow {
  final switch (kind) {
  case AnalyticsErrorKind.invalid:
    return "BadRequest";
  case AnalyticsErrorKind.notFound:
    return "NotFound";
  case AnalyticsErrorKind.conflict:
    return "Conflict";
  case AnalyticsErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case AnalyticsErrorKind.unauthorized:
    return "Unauthorized";
  case AnalyticsErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(AnalyticsException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating AnalyticsException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (AnalyticsException e)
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

  assert(status(() { translated!int(delegate int() { throw AnalyticsException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw AnalyticsException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
