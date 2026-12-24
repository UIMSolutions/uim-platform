/* global QUnit */
sap.ui.define(["uim/situationautomation/model/models", "uim/situationautomation/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("1433"), 1433);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("SituationTemplates", "it's"), "/SituationTemplates('it''s')");
  });

  QUnit.test("situation states, operators and targets", function (assert) {
    assert.deepEqual(models.nextStatuses("open"), ["inProgress", "escalated", "resolved", "dismissed"]);
    assert.deepEqual(models.nextStatuses("escalated"), ["inProgress", "resolved", "dismissed"], "no way back to open");
    assert.deepEqual(models.nextStatuses("resolved"), ["open"], "closed situations can only be reopened");
    assert.deepEqual(models.nextStatuses("unknown"), []);
    assert.ok(models.isClosed("dismissed") && !models.isClosed("escalated"));
    assert.ok(models.needsValue("equals") && !models.needsValue("always") && !models.needsValue("isEmpty"));
    assert.ok(models.targetHint("webhook").indexOf("https://") === 0);
    assert.strictEqual(models.targetHint("unknown"), "");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/situationSeverities").map(function (i) { return i.key; }),
      ["low", "medium", "high", "critical"]);
    assert.strictEqual(view.getProperty("/lists/situationStates").length, 5);
    assert.strictEqual(view.getProperty("/lists/conditionOperators").length, 11);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.deepEqual(view.getProperty("/templateChoices"), []);
    assert.strictEqual(models.KPIS[0][0], "openSituations");
  });
});
