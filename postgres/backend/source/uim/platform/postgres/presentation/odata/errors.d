/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.postgres.presentation.odata.errors;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(PostgresErrorKind kind) pure nothrow {
  final switch (kind) {
  case PostgresErrorKind.invalid:
    return 400;
  case PostgresErrorKind.notFound:
    return 404;
  case PostgresErrorKind.conflict:
    return 409;
  case PostgresErrorKind.ruleViolation:
    return 422;
  case PostgresErrorKind.unauthorized:
    return 401;
  case PostgresErrorKind.forbidden:
    return 403;
  }
}

string codeOf(PostgresErrorKind kind) pure nothrow {
  final switch (kind) {
  case PostgresErrorKind.invalid:
    return "BadRequest";
  case PostgresErrorKind.notFound:
    return "NotFound";
  case PostgresErrorKind.conflict:
    return "Conflict";
  case PostgresErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case PostgresErrorKind.unauthorized:
    return "Unauthorized";
  case PostgresErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(PostgresException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating PostgresException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (PostgresException e)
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

  assert(status(() { translated!int(delegate int() { throw PostgresException.exists("account", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw PostgresException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
