/* global QUnit */
sap.ui.define(["uim/alertnotification/model/dialogs", "uim/alertnotification/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("routing configuration payloads", function (assert) {
    var condition = Object.assign(models.emptyForms().condition, { name: "Production", propertyKey: "tag", tagKey: "env",
      predicate: "equals", propertyValue: "prod", labels: "team:ops, prod" });
    var created = dialogs.condition.payload(condition);
    assert.deepEqual(created, { name: "Production", propertyKey: "tag", tagKey: "env", predicate: "equals",
      propertyValue: "prod", mandatory: false, labels: ["team:ops", "prod"] }, "empty values are left to the backend");
    var exists = dialogs.condition.payload(Object.assign(models.emptyForms().condition, { id: "c", name: "Region set",
      propertyKey: "region", tagKey: "env", predicate: "exists", propertyValue: "x", edit: true }));
    assert.strictEqual(exists.tagKey, "", "a tag key only for tags");
    assert.strictEqual(exists.propertyValue, "", "exists takes no value");
    assert.notOk("id" in exists || "edit" in exists, "the key is not patched");
    assert.deepEqual(exists.labels, [], "an empty list clears on PATCH");

    var store = dialogs.action.payload(Object.assign(models.emptyForms().action, { name: "Store", type: "store",
      destination: "ignored" }));
    assert.notOk("destination" in store, "the event store has no destination");
    assert.strictEqual(store.state, "enabled");
    var hook = dialogs.action.payload(Object.assign(models.emptyForms().action, { id: "a", name: "Hook", type: "webhook",
      destination: "https://hooks.example.com", state: "disabled", edit: true }));
    assert.notOk("state" in hook, "the state changes via SetActionState only");
    assert.strictEqual(hook.fallbackActionId, "", "an empty fallback clears it");

    var subscription = dialogs.subscription.payload(Object.assign(models.emptyForms().subscription, { name: "Prod",
      conditionIds: "production, critical", actionIds: "ops-mail" }));
    assert.deepEqual(subscription.conditionIds, ["production", "critical"]);
    assert.deepEqual(subscription.actionIds, ["ops-mail"]);
    assert.notOk("state" in dialogs.subscription.payload(Object.assign({}, subscription, { id: "s", edit: true,
      conditionIds: "a", actionIds: "b" })), "the state changes via SetSubscriptionState only");
  });

  QUnit.test("events and snoozes", function (assert) {
    var form = Object.assign(models.emptyForms().event, { eventType: "DeploymentFailed", subject: "Deploy failed",
      severity: "error", tags: "env = prod, team=ops\nurgent", preview: { matched: true } });
    assert.deepEqual(dialogs.event.payload(form), { eventType: "DeploymentFailed", category: "notification",
      severity: "error", subject: "Deploy failed", tags: ["env=prod", "team=ops", "urgent"] });
    assert.notOk("tags" in dialogs.event.payload(Object.assign({}, form, { tags: "" })), "no tags: left out");
    assert.strictEqual(dialogs.event.set, "Events");
    var snooze = Object.assign(models.emptyForms().snooze, { id: "s", minutes: "240" });
    assert.strictEqual(dialogs.snooze.action(snooze), "SnoozeSubscription");
    assert.deepEqual(dialogs.snooze.payload(snooze), { id: "s", minutes: 240 });
    assert.deepEqual(dialogs.snooze.payload(Object.assign(snooze, { minutes: "0" })), { id: "s", minutes: 0 }, "0 resumes");
  });
});
