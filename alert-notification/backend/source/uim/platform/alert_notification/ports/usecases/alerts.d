/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the routing configuration (conditions, actions,
/// subscriptions), the events with their deliveries and the housekeeping.
module uim.platform.alert_notification.ports.usecases.alerts;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Conditions (Configure).
interface IManageConditions : IManageResource!(Condition, ConditionId, ConditionInput) {
}

interface IManageActions : IManageResource!(Action, ActionId, ActionInput) {
  /// enabled | disabled (Operate).
  Action setState(TenantId t, ActionId id, string state, const Caller caller);
  /// Send a test notification through the action (Operate); returns the
  /// delivery (a test: it does not count for the KPIs or the event status).
  Delivery sendTest(TenantId t, ActionId id, const Caller caller);
}

interface IManageSubscriptions : IManageResource!(Subscription, SubscriptionId, SubscriptionInput) {
  /// enabled | disabled (Operate).
  Subscription setState(TenantId t, SubscriptionId id, string state, const Caller caller);
  /// Pause the subscription for minutes (1 … 43200); 0 ends the pause (Operate).
  Subscription snooze(TenantId t, SubscriptionId id, long minutes, const Caller caller);
}

/// Events: create = send (Produce; the event is routed at once), read
/// (Read), delete (Configure, with its deliveries). Events cannot change.
interface IManageEvents : IManageResource!(AlertEvent, AlertEventId, EventInput) {
  /// The subscriptions and actions an event would reach, without sending
  /// it (Read).
  RoutingPreview preview(CreateCommand!EventInput c);
}

/// Deliveries (Read) and the retry of failed ones (Operate).
interface IManageDeliveries {
  Delivery[] list(TenantId t, const Caller caller);
  Delivery get(TenantId t, DeliveryId id, const Caller caller);
  /// Attempt a failed delivery again (the attempts start over).
  Delivery retry(TenantId t, DeliveryId id, const Caller caller);
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Retry due deliveries (with fallbacks), end expired snoozes, remove
  /// events (with their deliveries) beyond the event retention and purge
  /// the audit log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
