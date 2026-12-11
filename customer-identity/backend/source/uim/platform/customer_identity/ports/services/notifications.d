/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (customers locked by failed logins, bursts of failed customer logins,
/// customers waiting for their e-mail verification, customers with
/// outdated required consents, inactive providers with linked identities,
/// expiring applications, quotas nearly used up, suspended tenants, locked
/// users, failed logins of users) and what others changed recently.
/// Computed on request, in the caller's language; the client keeps the
/// read state.
module uim.platform.customer_identity.ports.services.notifications;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// lockedCustomer, customerLoginFailures, pendingVerification, outdatedConsents, inactiveProvider, expiringAccount, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// customer | statement | provider | screenSet | policy | account | tenant | user | log | events | ""
  string targetId;
  string parentId; /// e.g. the customer of a consent
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
