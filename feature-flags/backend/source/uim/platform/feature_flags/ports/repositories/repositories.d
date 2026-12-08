/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.feature_flags.ports.repositories.repositories;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

interface IConditionRepository : IAnsRepository!(Condition, ConditionId) {
}

interface IActionRepository : IAnsRepository!(Action, ActionId) {
}

interface ISubscriptionRepository : IAnsRepository!(Subscription, SubscriptionId) {
}

interface IAlertEventRepository : IAnsRepository!(AlertEvent, AlertEventId) {
  /// Events created before the cut-off (std time); oldest first.
  AlertEvent[] findBefore(TenantId t, long cutoff);
  /// Number of events created at or after since (optionally error and fatal only).
  size_t countSince(TenantId t, long since, bool criticalOnly = false);
}

interface IDeliveryRepository : IAnsRepository!(Delivery, DeliveryId) {
  /// Pending deliveries whose next attempt is due.
  Delivery[] findDue(TenantId t, long now);
}

interface IRoleRepository : IAnsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IAnsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IAnsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct FflRepositories {
  IConditionRepository conditions;
  IActionRepository actions;
  ISubscriptionRepository subscriptions;
  IAlertEventRepository events;
  IDeliveryRepository deliveries;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
