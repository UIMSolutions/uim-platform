/* global QUnit */
sap.ui.define(["uim/postgres/model/models", "uim/postgres/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("1433"), 1433);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Instances", "it's"), "/Instances('it''s')");
  });

  QUnit.test("lists and filters", function (assert) {
    Object.keys(models.TYPES).forEach(function (type) {
      assert.ok(models.RESOURCES[models.TYPES[type]], type + " has a list");
    });
    var filters = models.emptyFilters();
    assert.deepEqual(filters.bindings, { instanceId: "", status: "", expiring: "" });
    filters.bindings.status = "active";
    assert.strictEqual(models.emptyFilters().bindings.status, "", "every call gives new filters");
    models.KPIS.forEach(function (kpi) {
      var parts = kpi[2].split("?");
      if (parts[1]) {
        parts[1].split("&").forEach(function (pair) {
          assert.ok(pair.split("=")[0] in models.RESOURCES[parts[0]].filters, kpi[0] + " uses a known filter");
        });
      }
    });
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/engineVersions").length, 5);
    assert.strictEqual(view.getProperty("/lists/databaseRoles/0/key"), "readonly");
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.deepEqual(view.getProperty("/instanceChoices"), []);
    assert.strictEqual(models.KPIS[0][0], "activeInstances");
  });
});
