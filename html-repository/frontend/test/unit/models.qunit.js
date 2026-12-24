/* global QUnit */
sap.ui.define(["uim/htmlrepository/model/models", "uim/htmlrepository/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("1433"), 1433);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Apps", "it's"), "/Apps('it''s')");
  });

  QUnit.test("version states and codes", function (assert) {
    assert.deepEqual(models.nextStatuses("draft"), ["active", "archived"]);
    assert.deepEqual(models.nextStatuses("deprecated"), ["active", "archived"], "rollback or archive");
    assert.deepEqual(models.nextStatuses("archived"), [], "final");
    assert.deepEqual(models.nextStatuses("unknown"), []);
    assert.ok(models.isVersionCode("1.0.0") && models.isVersionCode("2.1.0-rc.1") && !models.isVersionCode("1.0"));
    assert.strictEqual(models.nextVersionCode("1.2.3"), "1.3.0");
    assert.strictEqual(models.nextVersionCode("x"), "1.0.0");
    assert.ok(models.isArchive("dist.ZIP") && !models.isArchive("index.html"));
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/hostPlans").map(function (i) { return i.key; }), ["app-host", "app-runtime"]);
    assert.strictEqual(view.getProperty("/lists/versionStates").length, 4);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.deepEqual(view.getProperty("/appChoices"), []);
    assert.strictEqual(models.KPIS[0][0], "appHosts");
  });
});
