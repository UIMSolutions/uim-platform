/* global QUnit */
sap.ui.define(["uim/abap/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Programs", "it's"), "/Programs('it''s')");
  });

  QUnit.test("templates, file names and diagnostics", function (assert) {
    assert.strictEqual(models.template("report", "ZUIM_HELLO").indexOf("REPORT zuim_hello."), 0);
    assert.strictEqual(models.template("classPool", "ZCL_X").indexOf("CLASS zcl_x DEFINITION"), 0);
    assert.strictEqual(models.template("typePool", ""), "TYPE-POOL zprogram.\n");
    assert.strictEqual(models.template("unknown", "Z"), "");
    assert.strictEqual(models.nameOf("zuim-hello.abap"), "ZUIM_HELLO");
    assert.deepEqual(models.diagnostics("[{\"code\":\"ABAP-S001\"}]"), [{ code: "ABAP-S001" }]);
    assert.deepEqual(models.diagnostics("not json"), []);
    assert.deepEqual(models.diagnostics([{ line: 1 }]), [{ line: 1 }], "arrays as they are");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["program", "compile", "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.program.packageName, "$TMP");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/programTypes").length, 8);
    assert.deepEqual(view.getProperty("/lists/compileStates").map(function (i) { return i.key; }),
      ["notCompiled", "succeeded", "failed"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(view.getProperty("/editor/dirty"), false);
    assert.strictEqual(models.KPIS[0][0], "programs");
  });
});
