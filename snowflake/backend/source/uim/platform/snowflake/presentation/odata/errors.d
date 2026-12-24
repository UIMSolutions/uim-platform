/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.snowflake.presentation.odata.errors;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(SnowflakeErrorKind kind) pure nothrow {
  final switch (kind) {
  case SnowflakeErrorKind.invalid:
    return 400;
  case SnowflakeErrorKind.notFound:
    return 404;
  case SnowflakeErrorKind.conflict:
    return 409;
  case SnowflakeErrorKind.ruleViolation:
    return 422;
  case SnowflakeErrorKind.unauthorized:
    return 401;
  case SnowflakeErrorKind.forbidden:
    return 403;
  }
}

string codeOf(SnowflakeErrorKind kind) pure nothrow {
  final switch (kind) {
  case SnowflakeErrorKind.invalid:
    return "BadRequest";
  case SnowflakeErrorKind.notFound:
    return "NotFound";
  case SnowflakeErrorKind.conflict:
    return "Conflict";
  case SnowflakeErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case SnowflakeErrorKind.unauthorized:
    return "Unauthorized";
  case SnowflakeErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(SnowflakeException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating SnowflakeException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (SnowflakeException e)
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

  assert(status(() { translated!int(delegate int() { throw SnowflakeException.exists("account", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw SnowflakeException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
