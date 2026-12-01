/* global QUnit */
sap.ui.define(["uim/print/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    ["queue", "printer", "client", "document", "task", "print", "user", "role"].forEach(function (key) {
      assert.ok(forms[key], key);
    });
    assert.strictEqual(forms.task.copies, 1);
    assert.strictEqual(forms.user.roles, "PrintUser");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/taskStatuses").length, 6);
    assert.strictEqual(view.getProperty("/lists/protocols")[3].key, "raw-socket");
    assert.deepEqual(models.list("A4, Letter"), ["A4", "Letter"]);
    assert.strictEqual(models.entityPath("Tasks", "it's"), "/Tasks('it''s')");
  });
});
