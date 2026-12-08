/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.redis.presentation.odata.errors;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(RdsErrorKind kind) pure nothrow {
  final switch (kind) {
  case RdsErrorKind.invalid:
    return 400;
  case RdsErrorKind.notFound:
    return 404;
  case RdsErrorKind.conflict:
    return 409;
  case RdsErrorKind.ruleViolation:
    return 422;
  case RdsErrorKind.unauthorized:
    return 401;
  case RdsErrorKind.forbidden:
    return 403;
  }
}

string codeOf(RdsErrorKind kind) pure nothrow {
  final switch (kind) {
  case RdsErrorKind.invalid:
    return "BadRequest";
  case RdsErrorKind.notFound:
    return "NotFound";
  case RdsErrorKind.conflict:
    return "Conflict";
  case RdsErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case RdsErrorKind.unauthorized:
    return "Unauthorized";
  case RdsErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(RedisException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating RedisException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (RedisException e)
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

  assert(status(() { translated!int(delegate int() { throw RdsException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw RdsException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
