/* global QUnit */
sap.ui.define(["uim/solutionlifecycle/model/models", "uim/solutionlifecycle/model/dialogs"], function (models, DIALOGS) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("1433"), 1433);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("MtaArchives", "it's"), "/MtaArchives('it''s')");
  });

  QUnit.test("modules and descriptors", function (assert) {
    assert.deepEqual(models.modules("[{\"name\": \"srv\"}]"), [{ name: "srv" }]);
    assert.deepEqual(models.modules(""), []);
    assert.deepEqual(models.modules("{"), [], "no JSON: no modules");
    assert.deepEqual(models.descriptorFacts("{\"ID\": \"a.b\", \"version\": \"1.0.0\"}"),
      { mtaId: "a.b", mtaVersion: "1.0.0", description: "" });
    assert.strictEqual(models.descriptorFacts("ID: a.b"), null, "YAML is not taken");
    assert.strictEqual(models.descriptorFacts("[]"), null);
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    Object.keys(DIALOGS).forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/solutionTypes").map(function (i) { return i.key; }), ["standard", "provided"]);
    assert.strictEqual(view.getProperty("/lists/operationTypes").length, 5);
    assert.strictEqual(view.getProperty("/lists/operationStates").length, 5);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.deepEqual(view.getProperty("/archiveChoices"), []);
    assert.strictEqual(models.KPIS[0][0], "deployedSolutions");
  });
});
