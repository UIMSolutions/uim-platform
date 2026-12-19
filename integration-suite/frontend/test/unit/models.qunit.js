/* global QUnit */
sap.ui.define(["uim/integrationsuite/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines, pairs and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("message=a, b\n\n region=eu10 "), ["message=a, b", "region=eu10"], "inputs keep their commas");
    assert.deepEqual(models.pairs(["app=42", "flag"]), [{ key: "app", value: "42" }, { key: "flag", value: "" }]);
    assert.deepEqual(models.parseJson("[1]", []), [1]);
    assert.deepEqual(models.parseJson("{oops", []), [], "invalid JSON: the fallback");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("IntegrationFlows", "it's"), "/IntegrationFlows('it''s')");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["package", "flow", "mapping", "send", "publish", "apiProxy", "apiProduct", "queue", "subscription", "partner",
      "webhook", "account", "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.flow.senderAdapter, "http");
    assert.strictEqual(forms.queue.maxMessages, "10000");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/accountScopes").map(function (i) { return i.key; }),
      ["Read", "Operate", "Develop", "Configure"], "service accounts never get Admin");
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(models.KPIS[0][0], "packages");
    assert.deepEqual(view.getProperty("/lists/messageStates").map(function (i) { return i.key; }),
      ["completed", "failed", "retried", "cancelled"]);
  });
});
