/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Translate business exceptions to the protocol neutral EntitySetException,
/// with the message in the caller's language.
module uim.platform.health_fhir.presentation.odata.errors;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// HTTP status and code of an error kind.
int statusOf(HealthFhirErrorKind kind) pure nothrow {
  final switch (kind) {
  case HealthFhirErrorKind.invalid:
    return 400;
  case HealthFhirErrorKind.notFound:
    return 404;
  case HealthFhirErrorKind.conflict:
    return 409;
  case HealthFhirErrorKind.ruleViolation:
    return 422;
  case HealthFhirErrorKind.unauthorized:
    return 401;
  case HealthFhirErrorKind.forbidden:
    return 403;
  }
}

string codeOf(HealthFhirErrorKind kind) pure nothrow {
  final switch (kind) {
  case HealthFhirErrorKind.invalid:
    return "BadRequest";
  case HealthFhirErrorKind.notFound:
    return "NotFound";
  case HealthFhirErrorKind.conflict:
    return "Conflict";
  case HealthFhirErrorKind.ruleViolation:
    return "BusinessRuleViolation";
  case HealthFhirErrorKind.unauthorized:
    return "Unauthorized";
  case HealthFhirErrorKind.forbidden:
    return "Forbidden";
  }
}

EntitySetException toEntitySetException(HealthFhirException e) {
  return new EntitySetException(statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
}

/// Run dg, translating HealthFhirException (and localizing engine errors).
T translated(T)(scope T delegate() @safe dg) {
  try
    return dg();
  catch (HealthFhirException e)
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

  assert(status(() { translated!int(delegate int() { throw HealthFhirException.exists("instance", "x"); }); }) == 409);
  assert(status(() { translated!int(delegate int() { throw HealthFhirException.forbidden("error.missingScope", "Admin"); }); }) == 403);
}
