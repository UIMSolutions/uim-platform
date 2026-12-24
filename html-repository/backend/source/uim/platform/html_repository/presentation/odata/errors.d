/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.html_repository.presentation.odata.errors;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(HtmlRepositoryErrorKind kind) pure nothrow {
  final switch (kind) {
  case HtmlRepositoryErrorKind.invalid:
    return 400;
  case HtmlRepositoryErrorKind.notFound:
    return 404;
  case HtmlRepositoryErrorKind.conflict:
    return 409;
  case HtmlRepositoryErrorKind.ruleViolation:
    return 422;
  case HtmlRepositoryErrorKind.unauthorized:
    return 401;
  case HtmlRepositoryErrorKind.forbidden:
    return 403;
  }
}

string codeOf(HtmlRepositoryErrorKind kind) pure nothrow {
  final switch (kind) {
  case HtmlRepositoryErrorKind.invalid:
    return "BadRequest";
  case HtmlRepositoryErrorKind.notFound:
    return "NotFound";
  case HtmlRepositoryErrorKind.conflict:
    return "Conflict";
  case HtmlRepositoryErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case HtmlRepositoryErrorKind.unauthorized:
    return "Unauthorized";
  case HtmlRepositoryErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(HtmlRepositoryException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating HtmlRepositoryException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (HtmlRepositoryException e)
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

  assert(status(() { translated!int(delegate int() { throw HtmlRepositoryException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw HtmlRepositoryException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
