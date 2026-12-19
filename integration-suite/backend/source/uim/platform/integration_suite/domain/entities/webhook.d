/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A webhook: an endpoint that is called (HTTP POST, JSON) when subscribed
/// events happen (flow.deployed, message.failed, api.published, …). Without
/// allowOutboundHttp the calls are simulated. Three failed deliveries in a
/// row mark the webhook as failing (notification).
module uim.platform.integration_suite.domain.entities.webhook;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum int failingAfter = 3;

struct Webhook {
  mixin TenantEntity!WebhookId;

  string name;
  string description;
  string url;
  string[] events;
  bool active = true;
  long deliveries;
  long failures;
  int consecutiveFailures;
  long lastDeliveryAt;
  int lastStatus;
  string lastError;

  bool subscribes(string event) const {
    return active && events.canFind(event);
  }

  bool isFailing() const {
    return consecutiveFailures >= failingAfter;
  }

  /// Count a delivery (2xx: success).
  void recordDelivery(long at, int status, string error) {
    deliveries++;
    lastDeliveryAt = at;
    lastStatus = status;
    lastError = error.length > 500 ? error[0 .. 500] : error;
    if (status >= 200 && status < 300 && error.length == 0)
      consecutiveFailures = 0;
    else {
      failures++;
      consecutiveFailures++;
    }
  }

  void validate() const {
    requireId(id.value, "webhookId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireWebhookUrl(url);
    if (events.length == 0)
      throw IsuException.invalid("error.required", "@field.events");
    foreach (e; events)
      if (!webhookEvents.canFind(e))
        throw IsuException.invalid("error.invalidValue", "@field.events", e, webhookEvents.join(", "));
  }
}

///
unittest {
  Webhook w;
  w.id = WebhookId("soc");
  w.name = "SOC";
  w.url = "https://soc.example.com/hooks";
  assert(failsWith(IsuErrorKind.invalid, () { w.validate(); }), "events");
  w.events = ["message.failed"];
  w.validate();
  assert(w.subscribes("message.failed") && !w.subscribes("message.completed"));
  foreach (_; 0 .. 3)
    w.recordDelivery(1, 503, "");
  assert(w.isFailing && w.failures == 3);
  w.recordDelivery(2, 200, "");
  assert(!w.isFailing && w.deliveries == 4);
  w.events = ["message.exploded"];
  assert(failsWith(IsuErrorKind.invalid, () { w.validate(); }));
}
