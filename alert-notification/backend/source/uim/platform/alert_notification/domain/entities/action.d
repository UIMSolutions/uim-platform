/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An action: where matched events go — the store of the consumer (pull)
/// API, e-mail recipients or an http(s) endpoint (webhook, Slack, Microsoft
/// Teams, ServiceNow, PagerDuty, Jira). A disabled action receives nothing.
/// If a delivery fails for good the fallback action (if any) gets the event.
/// The counters summarize the deliveries of the action.
module uim.platform.alert_notification.domain.entities.action;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Most e-mail recipients of an action.
enum size_t maxRecipients = 50;

struct Action {
  mixin TenantEntity!ActionId;

  string name; /// unique per tenant
  string description;
  ActionType type_ = ActionType.store;
  ResourceState state = ResourceState.enabled;
  string destination; /// e-mail recipients or http(s) URL ("" for store)
  string fallbackActionId; /// action used when a delivery fails for good
  string[] labels;
  long deliveredCount;
  long failedCount;
  long lastDeliveredAt;
  long lastFailedAt;

  bool isEnabled() const {
    return state == ResourceState.enabled;
  }

  void validate() const {
    requireId(id.value, "actionId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireDestination(type_, destination);
    requireOptionalId(fallbackActionId, "fallbackActionId");
    if (fallbackActionId == id.value)
      throw AnsException.ruleViolation("rule.fallbackSelf");
    requireLabels(labels);
  }
}

/// The destination fits the type: none for store, 1-50 e-mail addresses
/// for email, an http(s) URL for the others.
void requireDestination(ActionType type, string destination) {
  auto d = destination.strip;
  requireMaxLength(d, 2000, "destination");
  if (type == ActionType.store) {
    if (d.length)
      throw AnsException.invalid("error.storeNoDestination");
    return;
  }
  if (d.length == 0)
    throw AnsException.invalid("error.required", "@field.destination");
  if (type == ActionType.email) {
    auto recipients = emailList(d);
    if (recipients.length > maxRecipients)
      throw AnsException.invalid("error.tooManyRecipients", maxRecipients.to!string);
    foreach (r; recipients)
      requireEmail(r);
    return;
  }
  if (urlHost(d).length == 0)
    throw AnsException.invalid("error.invalidUrl", d);
}

///
unittest {
  Action a;
  a.id = ActionId("a1");
  a.name = "Store";
  a.validate();
  a.destination = "x";
  assert(failsWith(AnsErrorKind.invalid, () { a.validate(); }), "store has no destination");
  a.type_ = ActionType.email;
  a.destination = "ops@example.com, oncall@example.com";
  a.validate();
  a.destination = "ops@example";
  assert(failsWith(AnsErrorKind.invalid, () { a.validate(); }));
  a.type_ = ActionType.slack;
  a.destination = "https://hooks.slack.example/T1";
  a.validate();
  a.destination = "hooks.slack.example";
  assert(failsWith(AnsErrorKind.invalid, () { a.validate(); }));
  a.destination = "https://hooks.slack.example/T1";
  a.fallbackActionId = "a1";
  assert(failsWith(AnsErrorKind.ruleViolation, () { a.validate(); }));
}
