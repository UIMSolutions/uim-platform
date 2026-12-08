/* global QUnit */
sap.ui.define(["uim/alertnotification/model/models", "uim/alertnotification/model/dialogs"], function (models, dialogs) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    Object.keys(dialogs).forEach(function (key) {
      assert.ok(forms[key], "form of dialog " + key);
    });
    assert.strictEqual(forms.condition.predicate, "equals");
    assert.strictEqual(forms.action.state, "enabled");
    assert.strictEqual(forms.user.roles, "Viewer");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/actionTypes").length, 8);
    assert.strictEqual(view.getProperty("/lists/predicates").length, 10);
    assert.strictEqual(view.getProperty("/lists/severityFilters")[0].key, "critical");
    assert.strictEqual(view.getProperty("/lists/snoozeMinutes")[1].key, "60");
    assert.deepEqual(models.list("a, b\nc"), ["a", "b", "c"]);
    assert.deepEqual(models.tags("env = prod; urgent"), ["env=prod", "urgent"]);
    assert.strictEqual(models.entityPath("Conditions", "it's"), "/Conditions('it''s')");
  });

  QUnit.test("numbers", function (assert) {
    assert.strictEqual(models.number("1,5"), 1.5);
    assert.strictEqual(models.number(" 12 "), 12);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number(3), 3);
    assert.strictEqual(models.number("abc"), "abc", "invalid numbers are left to the backend to reject");
  });
});
