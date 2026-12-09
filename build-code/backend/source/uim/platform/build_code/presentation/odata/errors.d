/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.build_code.presentation.odata.errors;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(BcdErrorKind kind) pure nothrow {
  final switch (kind) {
  case BcdErrorKind.invalid:
    return 400;
  case BcdErrorKind.notFound:
    return 404;
  case BcdErrorKind.conflict:
    return 409;
  case BcdErrorKind.ruleViolation:
    return 422;
  case BcdErrorKind.unauthorized:
    return 401;
  case BcdErrorKind.forbidden:
    return 403;
  }
}

string codeOf(BcdErrorKind kind) pure nothrow {
  final switch (kind) {
  case BcdErrorKind.invalid:
    return "BadRequest";
  case BcdErrorKind.notFound:
    return "NotFound";
  case BcdErrorKind.conflict:
    return "Conflict";
  case BcdErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case BcdErrorKind.unauthorized:
    return "Unauthorized";
  case BcdErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(BuildCodeException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating BuildCodeException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (BuildCodeException e)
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

  assert(status(() { translated!int(delegate int() { throw BcdException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw BcdException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
