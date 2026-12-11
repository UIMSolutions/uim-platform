/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.customer_identity.presentation.odata.errors;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(CidErrorKind kind) pure nothrow {
  final switch (kind) {
  case CidErrorKind.invalid:
    return 400;
  case CidErrorKind.notFound:
    return 404;
  case CidErrorKind.conflict:
    return 409;
  case CidErrorKind.ruleViolation:
    return 422;
  case CidErrorKind.unauthorized:
    return 401;
  case CidErrorKind.forbidden:
    return 403;
  }
}

string codeOf(CidErrorKind kind) pure nothrow {
  final switch (kind) {
  case CidErrorKind.invalid:
    return "BadRequest";
  case CidErrorKind.notFound:
    return "NotFound";
  case CidErrorKind.conflict:
    return "Conflict";
  case CidErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case CidErrorKind.unauthorized:
    return "Unauthorized";
  case CidErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(CustomerIdentityException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating CustomerIdentityException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (CustomerIdentityException e)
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

  assert(status(() { translated!int(delegate int() { throw CidException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw CidException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
