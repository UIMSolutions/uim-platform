/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.kyma.domain.exceptions.kyma;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Base class of all business exceptions of the Kyma domain. `status` is the
/// HTTP-like status a driving adapter should report.
class KymaException : Exception {
  int status;
  /// Stable error code for clients (translation); "" = derived from the status.
  string code;

  this(string msg, int status = 400, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, file, line);
    this.status = status;
  }

  T withCode(this T)(string code) {
    this.code = code;
    return cast(T) this;
  }
}

/// The caller could not be authenticated.
class KymaUnauthorizedException : KymaException {
  this(string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, 401, file, line);
  }
}

/// The caller lacks a permission.
class KymaForbiddenException : KymaException {
  this(string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, 403, file, line);
  }
}

/// Input violates a business rule (invalid name, replicas, quantities, ...).
class KymaValidationException : KymaException {
  this(string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, 422, file, line);
  }
}

/// A referenced aggregate does not exist.
class KymaNotFoundException : KymaException {
  this(string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, 404, file, line);
  }
}

/// The operation conflicts with the current state (duplicate name, dependents, wrong status).
class KymaConflictException : KymaException {
  this(string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, 409, file, line);
  }
}

/// Throw a validation exception unless `condition` holds.
void validate(bool condition, lazy string message) {
  if (!condition)
    throw new KymaValidationException(message);
}

/// Throw a conflict exception unless `condition` holds.
void ensureState(bool condition, lazy string message) {
  if (!condition)
    throw new KymaConflictException(message);
}
