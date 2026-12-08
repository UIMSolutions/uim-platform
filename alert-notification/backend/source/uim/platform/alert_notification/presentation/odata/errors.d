/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.alert_notification.presentation.odata.errors;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(AnsErrorKind kind) pure nothrow {
  final switch (kind) {
  case AnsErrorKind.invalid:
    return 400;
  case AnsErrorKind.notFound:
    return 404;
  case AnsErrorKind.conflict:
    return 409;
  case AnsErrorKind.ruleViolation:
    return 422;
  case AnsErrorKind.unauthorized:
    return 401;
  case AnsErrorKind.forbidden:
    return 403;
  }
}

string codeOf(AnsErrorKind kind) pure nothrow {
  final switch (kind) {
  case AnsErrorKind.invalid:
    return "BadRequest";
  case AnsErrorKind.notFound:
    return "NotFound";
  case AnsErrorKind.conflict:
    return "Conflict";
  case AnsErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case AnsErrorKind.unauthorized:
    return "Unauthorized";
  case AnsErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(AlertNotificationException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating AlertNotificationException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (AlertNotificationException e)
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

  assert(status(() { translated!int(delegate int() { throw AnsException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw AnsException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
