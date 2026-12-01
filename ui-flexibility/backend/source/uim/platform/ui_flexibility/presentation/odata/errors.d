/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.ui_flexibility.presentation.odata.errors;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(FlxErrorKind kind) pure nothrow {
  final switch (kind) {
  case FlxErrorKind.invalid:
    return 400;
  case FlxErrorKind.notFound:
    return 404;
  case FlxErrorKind.conflict:
    return 409;
  case FlxErrorKind.ruleViolation:
    return 422;
  case FlxErrorKind.unauthorized:
    return 401;
  case FlxErrorKind.forbidden:
    return 403;
  }
}

string codeOf(FlxErrorKind kind) pure nothrow {
  final switch (kind) {
  case FlxErrorKind.invalid:
    return "BadRequest";
  case FlxErrorKind.notFound:
    return "NotFound";
  case FlxErrorKind.conflict:
    return "Conflict";
  case FlxErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case FlxErrorKind.unauthorized:
    return "Unauthorized";
  case FlxErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(FlexibilityException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating FlexibilityException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (FlexibilityException e)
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

  assert(status(() { translated!int(delegate int() { throw FlxException.exists("change", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw FlxException.forbidden("error.otherUser"); }); }) == 403);
}
