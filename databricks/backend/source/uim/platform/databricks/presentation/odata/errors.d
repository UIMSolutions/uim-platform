/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.databricks.presentation.odata.errors;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(DbxErrorKind kind) pure nothrow {
  final switch (kind) {
  case DbxErrorKind.invalid:
    return 400;
  case DbxErrorKind.notFound:
    return 404;
  case DbxErrorKind.conflict:
    return 409;
  case DbxErrorKind.ruleViolation:
    return 422;
  case DbxErrorKind.unauthorized:
    return 401;
  case DbxErrorKind.forbidden:
    return 403;
  }
}

string codeOf(DbxErrorKind kind) pure nothrow {
  final switch (kind) {
  case DbxErrorKind.invalid:
    return "BadRequest";
  case DbxErrorKind.notFound:
    return "NotFound";
  case DbxErrorKind.conflict:
    return "Conflict";
  case DbxErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case DbxErrorKind.unauthorized:
    return "Unauthorized";
  case DbxErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(DatabricksException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating DatabricksException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (DatabricksException e)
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

  assert(status(() { translated!int(delegate int() { throw DbxException.exists("change", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw DbxException.forbidden("error.otherUser"); }); }) == 403);
}
