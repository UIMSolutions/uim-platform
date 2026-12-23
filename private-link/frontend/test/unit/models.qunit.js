/* global QUnit */
sap.ui.define(["uim/privatelink/model/models", "uim/privatelink/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("1433"), 1433);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("ServiceInstances", "it's"), "/ServiceInstances('it''s')");
  });

  QUnit.test("endpoint states and resource IDs", function (assert) {
    assert.deepEqual(models.nextStatuses("pendingAcceptance"), ["approved", "rejected", "failed"]);
    assert.deepEqual(models.nextStatuses("ready"), ["disconnected", "failed"]);
    assert.deepEqual(models.nextStatuses("rejected"), ["pendingAcceptance"], "a rejected request may be repeated");
    assert.deepEqual(models.nextStatuses("unknown"), []);
    assert.ok(models.resourceHint("aws").indexOf("com.amazonaws.vpce.") === 0);
    assert.ok(models.resourceHint("gcp").indexOf("serviceAttachments") > 0);
    assert.ok(models.resourceHint("").indexOf("/subscriptions/") === 0, "azure by default");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/iaasProviders").map(function (i) { return i.key; }), ["azure", "aws", "gcp"]);
    assert.strictEqual(view.getProperty("/lists/endpointStates").length, 6);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.deepEqual(view.getProperty("/instanceChoices"), []);
    assert.strictEqual(models.KPIS[0][0], "instances");
  });
});
