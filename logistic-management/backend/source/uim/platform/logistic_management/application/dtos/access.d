/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the built-in login, the own profile, the user
/// administration and the confirmation of warehouse tasks.
module uim.platform.logistic_management.application.dtos.access;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct LoginRequest {
  TenantId tenantId;
  string username;
  string password;
}

struct LoginResult {
  IssuedToken token;
  UserAccount user;
  string[] scopes;
}

struct ChangePasswordRequest {
  TenantId tenantId;
  UserId actor; /// the user changing the own password
  string currentPassword;
  string newPassword;
}

struct UpdateProfileRequest {
  TenantId tenantId;
  UserId actor; /// the user changing the own profile
  Patch!string displayName;
  Patch!string email;
  Patch!string language;
}

struct CreateUserRequest {
  TenantId tenantId;
  UserId actor;
  string id;
  string displayName;
  string email;
  string language = "en";
  string password;
  string[] roles;
  bool locked;
}

struct UpdateUserRequest {
  TenantId tenantId;
  UserId actor;
  string id;
  Patch!string displayName;
  Patch!string email;
  Patch!string language;
  Patch!string password;
  Patch!(string[]) roles;
  Patch!bool locked;
}

/// Confirm a warehouse task (Execute): the confirmed quantity (NaN = the
/// planned quantity; differences are logged) and optionally the bin the
/// goods actually went to.
struct ConfirmTaskRequest {
  TenantId tenantId;
  Caller caller;
  string id;
  double quantity = double.nan;
  string destinationBin;
}
