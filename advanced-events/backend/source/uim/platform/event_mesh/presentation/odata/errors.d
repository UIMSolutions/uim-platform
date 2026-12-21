/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.event_mesh.presentation.odata.errors;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(EventMeshErrorKind kind) pure nothrow {
  final switch (kind) {
  case EventMeshErrorKind.invalid:
    return 400;
  case EventMeshErrorKind.notFound:
    return 404;
  case EventMeshErrorKind.conflict:
    return 409;
  case EventMeshErrorKind.ruleViolation:
    return 422;
  case EventMeshErrorKind.unauthorized:
    return 401;
  case EventMeshErrorKind.forbidden:
    return 403;
  }
}

string codeOf(EventMeshErrorKind kind) pure nothrow {
  final switch (kind) {
  case EventMeshErrorKind.invalid:
    return "BadRequest";
  case EventMeshErrorKind.notFound:
    return "NotFound";
  case EventMeshErrorKind.conflict:
    return "Conflict";
  case EventMeshErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case EventMeshErrorKind.unauthorized:
    return "Unauthorized";
  case EventMeshErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(EventMeshException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating EventMeshException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (EventMeshException e)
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

  assert(status(() { translated!int(delegate int() { throw EventMeshException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw EventMeshException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
