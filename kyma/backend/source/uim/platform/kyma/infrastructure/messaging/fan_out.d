/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Delivers every domain event to several subscribers.
module uim.platform.kyma.infrastructure.messaging.fan_out;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class FanOutEventPublisher : IKymaEventPublisher {
  protected IKymaEventPublisher[] subscribers;

  this(IKymaEventPublisher[] subscribers) {
    this.subscribers = subscribers;
  }

  /// A failing subscriber neither stops the others nor the use case.
  void publish(string topic, Json payload) {
    foreach (s; subscribers) {
      try
        s.publish(topic, payload);
      catch (Exception e)
        logError("kyma: event %s could not be delivered: %s", topic, e.msg);
    }
  }
}
