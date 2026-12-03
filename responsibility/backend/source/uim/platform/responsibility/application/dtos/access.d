/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the built-in login, the own profile, the user
/// administration and the agent determination.
module uim.platform.responsibility.application.dtos.access;

import uim.platform.responsibility;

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

/// Determine (or simulate) the agents of a business object. The context is
/// given by id or found by the object type.
struct DetermineRequest {
  TenantId tenantId;
  Caller caller;
  string contextId;
  string objectType;
  string objectId;
  string callerApp;
  string attributes; /// flat JSON object
  string[] roles; /// RACI roles of the agents ([] = those of the rules)
  string at; /// ISO date or timestamp of the validity checks ("" = now)
  bool simulate; /// evaluate only, store nothing (Read)
}
