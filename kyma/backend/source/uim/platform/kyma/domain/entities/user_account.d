/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A user of the built-in login (authMode "jwt"). The id is the user name.
module uim.platform.kyma.domain.entities.user_account;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct UserAccount {
  mixin TenantEntity!UserAccountId;

  string displayName;
  string email;
  string language = "en";
  string theme = defaultTheme;
  string density = "auto";

  string passwordHash; /// self-describing salted hash, never leaves the backend
  /// Changes with every password change or lock; sessions issued before become invalid.
  string securityStamp;
  bool mustChangePassword;

  string[] roles; /// role ids
  bool locked; /// locked by an administrator
  int failedLogins;
  long lockedUntil; /// temporary lock after too many failed logins (std time)
  long lastLoginAt;

  bool isLockedAt(long now) const {
    return locked || lockedUntil > now;
  }

  /// Count a failed login; after maxFailures the account is locked for a while.
  void recordFailure(long now, int maxFailures, int lockMinutes) {
    failedLogins++;
    if (maxFailures > 0 && failedLogins >= maxFailures) {
      lockedUntil = now + lockMinutes * stdTimeMinute;
      failedLogins = 0;
    }
  }

  void recordSuccess(long now) {
    failedLogins = 0;
    lockedUntil = 0;
    lastLoginAt = now;
  }
}

///
unittest {
  UserAccount u;
  foreach (_; 0 .. 3)
    u.recordFailure(100, 3, 1);
  assert(u.isLockedAt(100) && !u.isLockedAt(100 + stdTimeMinute));
  u.recordSuccess(200);
  assert(!u.isLockedAt(200) && u.lastLoginAt == 200);
}
