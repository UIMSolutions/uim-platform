/* global QUnit */
sap.ui.define(["uim/eventmesh/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Queues", "it's"), "/Queues('it''s')");
  });

  QUnit.test("entities and their details", function (assert) {
    assert.strictEqual(models.entityOf("message").route, "messages");
    assert.strictEqual(models.entityOf("tenant"), undefined);
    assert.deepEqual(models.detailMembers({ "@odata.context": "x", id: "m", tenantId: "t", queueId: "q", queueName: "orders",
      topicId: "gone", topicName: null, topicSubscriptionsText: "a", payload: "{}", replyTo: "", publishTopics: [],
      shared: false, redeliveryCount: 0 }),
      ["id", "queueName", "topicId", "shared", "redeliveryCount"], "names instead of ids, nothing empty");
  });

  QUnit.test("forms, filters and the view model", function (assert) {
    var forms = models.emptyForms();
    ["broker", "queue", "topic", "subscription", "schema", "application", "bridge", "publish", "user", "role", "tenant"]
      .forEach(function (key) { assert.ok(forms[key], key + " form"); });
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/messageStates").length, 6);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    Object.keys(models.ENTITIES).forEach(function (set) {
      assert.ok(view.getProperty("/filters/" + models.ENTITIES[set].route), set + " has filters");
    });
  });
});
