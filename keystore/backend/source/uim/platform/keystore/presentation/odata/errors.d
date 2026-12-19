/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.keystore.presentation.odata.errors;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(KstErrorKind kind) pure nothrow {
  final switch (kind) {
  case KstErrorKind.invalid:
    return 400;
  case KstErrorKind.notFound:
    return 404;
  case KstErrorKind.conflict:
    return 409;
  case KstErrorKind.ruleViolation:
    return 422;
  case KstErrorKind.unauthorized:
    return 401;
  case KstErrorKind.forbidden:
    return 403;
  }
}

string codeOf(KstErrorKind kind) pure nothrow {
  final switch (kind) {
  case KstErrorKind.invalid:
    return "BadRequest";
  case KstErrorKind.notFound:
    return "NotFound";
  case KstErrorKind.conflict:
    return "Conflict";
  case KstErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case KstErrorKind.unauthorized:
    return "Unauthorized";
  case KstErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(KeystoreException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating KeystoreException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (KeystoreException e)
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

  assert(status(() { translated!int(delegate int() { throw KstException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw KstException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
