/* global QUnit */
sap.ui.define(["uim/responsibility/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    ["workspace", "cluster", "warehouse", "notebook", "job", "table", "dataProduct", "experiment", "model", "resize",
      "runJob", "version", "user", "role"].forEach(function (key) {
      assert.ok(forms[key], key);
    });
    assert.strictEqual(forms.cluster.numWorkers, 2);
    assert.strictEqual(forms.user.roles, "Developer");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/runStates").length, 7);
    assert.strictEqual(view.getProperty("/lists/warehouseSizes")[0].key, "2X-Small");
    assert.deepEqual(models.list("a, b"), ["a", "b"]);
    assert.deepEqual(models.lines("amount DECIMAL(15,2)\nid BIGINT"), ["amount DECIMAL(15,2)", "id BIGINT"]);
    assert.strictEqual(models.entityPath("Jobs", "it's"), "/Jobs('it''s')");
  });
});
