/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Repositories of users, roles, tenants and notifications.
module uim.platform.kyma.persistence.repositories.access;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class UserRepository : KymaRepository!(UserAccount, UserAccountId), IUserRepository {
  this() {
    super();
  }

  this(ITenantStore!(UserAccount, UserAccountId) store) {
    super(store);
  }
}

class RoleRepository : KymaRepository!(KymaRole, RoleId), IRoleRepository {
  this() {
    super();
  }

  this(ITenantStore!(KymaRole, RoleId) store) {
    super(store);
  }
}

class TenantEntryRepository : KymaRepository!(TenantEntry, TenantEntryId), ITenantEntryRepository {
  this() {
    super();
  }

  this(ITenantStore!(TenantEntry, TenantEntryId) store) {
    super(store);
  }
}

class NotificationRepository : KymaRepository!(KymaNotification, NotificationId), INotificationRepository {
  this() {
    super();
  }

  this(ITenantStore!(KymaNotification, NotificationId) store) {
    super(store);
  }
}

///
unittest {
  assert(tenantRepositoryTest(new UserRepository()));
  assert(tenantRepositoryTest(new RoleRepository()));
  assert(tenantRepositoryTest(new TenantEntryRepository()));
  assert(tenantRepositoryTest(new NotificationRepository()));
}
