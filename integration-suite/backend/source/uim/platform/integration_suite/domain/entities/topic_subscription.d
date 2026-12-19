/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A topic subscription: routes the events whose topic matches the pattern
/// ("sales/order/*/v1", "sales/>") into a queue.
module uim.platform.integration_suite.domain.entities.topic_subscription;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct TopicSubscription {
  mixin TenantEntity!TopicSubscriptionId;

  string queueId;
  string name;
  string topicPattern;
  SubscriptionStatus status = SubscriptionStatus.active;
  // runtime (computed)
  long matchedTotal;
  long lastMatchedAt; /// std time

  bool matches(string topic) const {
    return status == SubscriptionStatus.active && topicMatches(topicPattern, topic);
  }

  void validate() const {
    requireId(id.value, "subscriptionId");
    requireId(queueId, "queueId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    if (!isValidTopicPattern(topicPattern))
      throw IsuException.invalid("error.invalidTopicPattern", topicPattern);
  }
}

///
unittest {
  TopicSubscription s;
  s.id = TopicSubscriptionId("orders-created");
  s.queueId = "orders";
  s.name = "Created orders";
  s.topicPattern = "sales/order/created/>";
  s.validate();
  assert(s.matches("sales/order/created/v1") && !s.matches("sales/order/changed/v1"));
  s.status = SubscriptionStatus.inactive;
  assert(!s.matches("sales/order/created/v1"));
  s.topicPattern = "sales//x";
  assert(failsWith(IsuErrorKind.invalid, () { s.validate(); }));
}
