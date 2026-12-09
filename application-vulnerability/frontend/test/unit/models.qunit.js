/* global QUnit */
sap.ui.define(["uim/applicationvulnerability/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists and component lines", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.componentLines("a@1\n# x\n\n b@2 "), ["a@1", "b@2"]);
  });

  QUnit.test("numbers and dates", function (assert) {
    assert.strictEqual(models.number("1,5"), 1.5);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.endOfDay(new Date(2030, 5, 30)), "2030-06-30T23:59:59Z");
    assert.strictEqual(models.endOfDay(null), "");
    assert.strictEqual(models.entityPath("Applications", "it's"), "/Applications('it''s')");
  });

  QUnit.test("transitions of findings", function (assert) {
    assert.deepEqual(models.TRANSITIONS.open, ["inProgress", "resolved", "falsePositive"]);
    assert.deepEqual(models.TRANSITIONS.accepted, [], "accepted only through an exception");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["application", "component", "advisory", "import", "finding", "status", "exception", "decision", "user", "role"]
      .forEach(function (key) {
        assert.ok(forms[key], key + " form");
      });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/severities").map(function (i) { return i.key; }),
      ["critical", "high", "medium", "low", "none"]);
    assert.strictEqual(view.getProperty("/findingSpecial"), "active");
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
  });
});
