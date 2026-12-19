/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (failed messages, failed deployments, flows with undeployed changes,
/// full queues, failing webhooks, expiring service accounts, quotas nearly
/// used up, suspended tenants, locked users, failed logins) and what others
/// changed recently. Computed on request, in the caller's language; the
/// client keeps the read state.
module uim.platform.integration_suite.ports.services.notifications;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// failedMessages, failedDeployment, undeployedChanges, fullQueue, failingWebhook, expiringAccount, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// flow | message | queue | package | mapping | apiProxy | apiProduct | subscription | partner | webhook | account | tenant | user | log | ""
  string targetId;
  string parentId; /// e.g. the package of a flow
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
