/* global QUnit */
sap.ui.define(["uim/alertnotification/model/models", "uim/alertnotification/model/dialogs"], function (models, dialogs) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    Object.keys(dialogs).forEach(function (key) {
      assert.ok(forms[key], "form of dialog " + key);
    });
    assert.strictEqual(forms.instance.maxMemoryPolicy, "volatile-lru");
    assert.strictEqual(forms.cacheEntry.entryType, "string");
    assert.strictEqual(forms.user.roles, "Viewer");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/maxMemoryPolicies").length, 8);
    assert.strictEqual(view.getProperty("/lists/instanceStatuses")[0].key, "provisioning");
    assert.deepEqual(models.list("a, b\nc"), ["a", "b", "c"]);
    assert.strictEqual(models.entityPath("ServicePlans", "it's"), "/ServicePlans('it''s')");
  });

  QUnit.test("numbers", function (assert) {
    assert.strictEqual(models.number("1,5"), 1.5);
    assert.strictEqual(models.number(" 12 "), 12);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number(3), 3);
    assert.strictEqual(models.number("abc"), "abc", "invalid numbers are left to the backend to reject");
  });

  QUnit.test("status networks", function (assert) {
    assert.deepEqual(models.targets("SetInstanceStatus", "active"), ["updating", "stopped", "deleting"]);
    assert.deepEqual(models.targets("SetInstanceStatus", "stopped"), ["active", "deleting"]);
    assert.deepEqual(models.targets("SetBackupStatus", "running"), ["completed", "failed"]);
    assert.deepEqual(models.targets("SetPlanStatus", "deprecated"), ["available"]);
    assert.deepEqual(models.targets("SetInstanceStatus", "deleted"), [], "final");
    assert.deepEqual(models.targets("SetNothing", "x"), []);
    models.LISTS.instanceStatuses.forEach(function (s) {
      models.targets("SetInstanceStatus", s).forEach(function (t) {
        assert.ok(models.LISTS.instanceStatuses.indexOf(t) >= 0, s + " → " + t);
      });
    });
  });
});
