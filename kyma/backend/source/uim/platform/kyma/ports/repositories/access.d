/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports: persistence of users, roles, tenants and notifications.
module uim.platform.kyma.ports.repositories.access;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

interface IUserRepository : ITenantRepository!(UserAccount, UserAccountId) {
}

interface IRoleRepository : ITenantRepository!(KymaRole, RoleId) {
}

interface ITenantEntryRepository : ITenantRepository!(TenantEntry, TenantEntryId) {
}

interface INotificationRepository : ITenantRepository!(KymaNotification, NotificationId) {
}
