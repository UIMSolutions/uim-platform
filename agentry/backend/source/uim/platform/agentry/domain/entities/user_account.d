/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.user_account;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// A user of the built-in login. The id is the (lower case) user name.
struct UserAccount {
  mixin TenantEntity!(UserAccountId);

  string displayName;
  string email;
  string language = "en";
  string[] roles;
  bool locked; /// locked by an administrator
  bool mustChangePassword = true;
  @writeOnly string password; /// new password (create / reset)
  @hidden string passwordHash;
  @hidden int failedLogins;
  @readOnly long lockedUntil; /// temporary lock after failed logins (stdTime)
  @readOnly long lastLoginAt;
  @hidden int sessionVersion; /// incremented to invalidate all tokens of the user

  bool isLockedAt(long now) const {
    return locked || lockedUntil > now;
  }
}
