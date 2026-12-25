/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port: login, own profile and password.
module uim.platform.agentry.ports.usecases.access;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct LoginRequest {
  TenantId tenantId;
  string userName;
  string password;
}

/// Outcome of a login or password change. errorCode is stable, so clients can
/// show the message in their language.
struct SessionResult {
  bool success;
  string errorCode;
  string message;
  UserAccount user;
  string[] scopes;
  string token;
  long expiresIn;

  static SessionResult failure(string code, string message) {
    SessionResult r;
    r.errorCode = code;
    r.message = message;
    return r;
  }
}

/// Claims of a session token.
struct SessionClaims {
  TenantId tenantId;
  string userName;
  int sessionVersion;
  string tokenId;
  long expiresAt; /// unix time
}

interface IAccess {
  SessionResult login(LoginRequest request);
  /// The current user and scopes of verified claims; fails for locked, deleted
  /// or changed users and for tokens that were logged out.
  SessionResult resume(SessionClaims claims);
  /// Invalidate one token.
  void logout(SessionClaims claims);
  /// All other sessions of the user end; the result has a new token.
  SessionResult changePassword(TenantId tenantId, string userName, string currentPassword, string newPassword);
  UsecaseResult updateProfile(TenantId tenantId, string userName, string displayName, string email, string language);
  /// Built-in roles and the first administrator of a tenant. Returns the
  /// initial password ("" if the tenant already has users).
  string bootstrapTenant(TenantId tenantId, string adminName, string password, string email, bool mustChange);
  /// Reset a password (recovery on the command line). Unlocks the user.
  UsecaseResult resetPassword(TenantId tenantId, string userName, string newPassword);
}
