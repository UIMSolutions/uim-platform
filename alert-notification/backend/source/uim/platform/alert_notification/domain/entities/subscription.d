/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A subscription: the routing rule that sends the events matching its
/// conditions to its actions. A disabled or snoozed subscription matches
/// nothing; snoozing ends by itself at snoozedUntil.
module uim.platform.alert_notification.domain.entities.subscription;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Most conditions and actions of a subscription.
enum size_t maxSubscriptionItems = 50;
/// Longest snooze (30 days).
enum long maxSnoozeSeconds = 30L * 86_400;

struct Subscription {
  mixin TenantEntity!SubscriptionId;

  string name; /// unique per tenant
  string description;
  string[] conditionIds;
  string[] actionIds;
  ResourceState state = ResourceState.enabled;
  long snoozedUntil; /// std time; 0 = not snoozed
  string[] labels;
  long matchedCount; /// events routed by the subscription
  long lastMatchedAt;

  bool isEnabled() const {
    return state == ResourceState.enabled;
  }

  bool isSnoozedAt(long now) const {
    return snoozedUntil > now;
  }

  /// Routes events now: enabled and not snoozed.
  bool isActiveAt(long now) const {
    return isEnabled && !isSnoozedAt(now);
  }

  void validate() const {
    requireId(id.value, "subscriptionId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    if (conditionIds.length == 0)
      throw AnsException.invalid("error.subscriptionConditions");
    if (actionIds.length == 0)
      throw AnsException.invalid("error.subscriptionActions");
    if (conditionIds.length > maxSubscriptionItems || actionIds.length > maxSubscriptionItems)
      throw AnsException.invalid("error.tooManyItems", maxSubscriptionItems.to!string);
    foreach (c; conditionIds)
      requireId(c, "conditionIds");
    foreach (a; actionIds)
      requireId(a, "actionIds");
    requireLabels(labels);
  }
}

///
unittest {
  Subscription s;
  s.id = SubscriptionId("s1");
  s.name = "Critical to ops";
  assert(failsWith(AnsErrorKind.invalid, () { s.validate(); }), "conditions required");
  s.conditionIds = ["critical"];
  assert(failsWith(AnsErrorKind.invalid, () { s.validate(); }), "actions required");
  s.actionIds = ["ops-mail"];
  s.validate();
  assert(s.isActiveAt(5));
  s.snoozedUntil = 10;
  assert(!s.isActiveAt(5) && s.isActiveAt(10));
  s.state = ResourceState.disabled;
  assert(!s.isActiveAt(20));
}
