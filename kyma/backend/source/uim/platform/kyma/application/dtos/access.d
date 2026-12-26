/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of login, profile, users, roles and tenants.
module uim.platform.kyma.application.dtos.access;

import std.datetime.systime : SysTime;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct LoginRequest {
  TenantId tenantId;
  string userName;
  string password;
}

/// An authenticated session of the built-in login.
struct AccessSession {
  UserAccount user;
  string[] scopes;
}

/// The settings users maintain themselves.
struct ProfileSpec {
  string displayName;
  string email;
  string language = "en";
  string theme = defaultTheme;
  string density = "auto";
}

/// The user fields an administrator maintains.
struct UserSpec {
  string displayName;
  string email;
  string language = "en";
  string[] roles;
  bool locked;
}

struct RoleSpec {
  string name;
  string description;
  string[] scopes;
}

struct CreateTenantRequest {
  string id;
  string name;
  string adminUser = "admin";
  string adminPassword; /// "" = generate one
}

/// Limits of the built-in login.
struct AccessPolicy {
  size_t minPasswordLength = 10;
  int maxFailedLogins = 5;
  int lockMinutes = 15;
}

/// A hit of the central search.
struct SearchHit {
  string type; /// resource type, e.g. "function", "user"
  string id;
  string name;
  string description;
  string context; /// namespace, host, …
  string status;
}

/// A notification as one user sees it.
struct NotificationView {
  NotificationId id;
  string kind;
  NotificationSeverity severity;
  string[] arguments;
  string targetType;
  string targetId;
  SysTime createdAt;
  bool read;
}
