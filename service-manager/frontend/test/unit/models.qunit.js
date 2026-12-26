/* global QUnit */
sap.ui.define(["uim/servicemanager/model/models", "uim/servicemanager/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, numbers and paths", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.strictEqual(models.number("20"), 20);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Users", "it's"), "/Users('it''s')");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/instanceStates/0/key"), "", "the filter starts with all");
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(models.KPIS[0][0], "instances");
  });
});
