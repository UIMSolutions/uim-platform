/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.private_link.presentation.odata.errors;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(PrivateLinkErrorKind kind) pure nothrow {
  final switch (kind) {
  case PrivateLinkErrorKind.invalid:
    return 400;
  case PrivateLinkErrorKind.notFound:
    return 404;
  case PrivateLinkErrorKind.conflict:
    return 409;
  case PrivateLinkErrorKind.ruleViolation:
    return 422;
  case PrivateLinkErrorKind.unauthorized:
    return 401;
  case PrivateLinkErrorKind.forbidden:
    return 403;
  }
}

string codeOf(PrivateLinkErrorKind kind) pure nothrow {
  final switch (kind) {
  case PrivateLinkErrorKind.invalid:
    return "BadRequest";
  case PrivateLinkErrorKind.notFound:
    return "NotFound";
  case PrivateLinkErrorKind.conflict:
    return "Conflict";
  case PrivateLinkErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case PrivateLinkErrorKind.unauthorized:
    return "Unauthorized";
  case PrivateLinkErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(PrivateLinkException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating PrivateLinkException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (PrivateLinkException e)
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

  assert(status(() { translated!int(delegate int() { throw PrivateLinkException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw PrivateLinkException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
