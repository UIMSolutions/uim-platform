/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.datasphere_composer.presentation.odata.errors;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(ComposerErrorKind kind) pure nothrow {
  final switch (kind) {
  case ComposerErrorKind.invalid:
    return 400;
  case ComposerErrorKind.notFound:
    return 404;
  case ComposerErrorKind.conflict:
    return 409;
  case ComposerErrorKind.ruleViolation:
    return 422;
  case ComposerErrorKind.unauthorized:
    return 401;
  case ComposerErrorKind.forbidden:
    return 403;
  }
}

string codeOf(ComposerErrorKind kind) pure nothrow {
  final switch (kind) {
  case ComposerErrorKind.invalid:
    return "BadRequest";
  case ComposerErrorKind.notFound:
    return "NotFound";
  case ComposerErrorKind.conflict:
    return "Conflict";
  case ComposerErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case ComposerErrorKind.unauthorized:
    return "Unauthorized";
  case ComposerErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(ComposerException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating ComposerException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (ComposerException e)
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

  assert(status(() { translated!int(delegate int() { throw ComposerException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw ComposerException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
