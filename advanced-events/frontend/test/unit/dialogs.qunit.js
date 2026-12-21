/* global QUnit */
sap.ui.define(["uim/eventmesh/model/dialogs", "uim/eventmesh/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("queue: create compact, the broker is fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().queue, { brokerServiceId: "eu", name: "orders", maxTtl: "60",
      maxMsgSize: "" });
    var create = DIALOGS.queue.payload(form);
    assert.strictEqual(create.maxTtl, 60, "numbers are numbers");
    assert.strictEqual(create.ingressEnabled, true);
    assert.notOk("maxMsgSize" in create || "description" in create || "deadMessageQueue" in create || "edit" in create,
      "empty values are left to the backend");
    assert.strictEqual(DIALOGS.queue.patch(form), "");
    Object.assign(form, { id: "q1", edit: true, deadMessageQueue: "" });
    var edit = DIALOGS.queue.payload(form);
    assert.strictEqual(DIALOGS.queue.patch(form), "q1");
    assert.notOk("brokerServiceId" in edit || "id" in edit);
    assert.strictEqual(edit.deadMessageQueue, "", "an empty reference is removed");
    assert.strictEqual(edit.maxMsgSize, 0, "refused by the backend, not silently ignored");
  });

  QUnit.test("application: topics one per line", function (assert) {
    var form = Object.assign(models.emptyForms().application, { brokerServiceId: "eu", name: "shop",
      publishTopics: "orders/>\n\n invoices/* " });
    assert.deepEqual(DIALOGS.application.payload(form).publishTopics, ["orders/>", "invoices/*"]);
    form.edit = true;
    assert.deepEqual(DIALOGS.application.payload(form).subscribeTopics, [], "an empty list is cleared");
  });

  QUnit.test("publish: to a topic or to a queue", function (assert) {
    var form = Object.assign(models.emptyForms().publish, { brokerServiceId: "eu", topicString: "a/b", queueId: "q",
      payload: "{}", timeToLive: "" });
    assert.strictEqual(DIALOGS.publish.action(), "PublishMessage");
    assert.deepEqual(DIALOGS.publish.required(form), ["topicString", "brokerServiceId", "payload"]);
    var toTopic = DIALOGS.publish.payload(form);
    assert.ok(toTopic.topicString === "a/b" && !("queueId" in toTopic) && !("destination" in toTopic) && !("timeToLive" in toTopic));
    form.destination = "queue";
    assert.deepEqual(DIALOGS.publish.required(form), ["queueId", "brokerServiceId", "payload"]);
    var toQueue = DIALOGS.publish.payload(form);
    assert.ok(toQueue.queueId === "q" && !("topicString" in toQueue));
  });

  QUnit.test("subscription: a queue only for queue based ones", function (assert) {
    var form = models.emptyForms().subscription;
    assert.ok(DIALOGS.subscription.required(form).indexOf("queueId") > 0);
    form.subscriptionType = "direct";
    assert.ok(DIALOGS.subscription.required(form).indexOf("queueId") < 0);
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxQueues: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxQueues, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxQueues = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxQueues, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Publish", description: "", edit: false }).scopes,
      ["Read", "Publish"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
