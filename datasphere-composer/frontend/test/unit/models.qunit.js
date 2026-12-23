/* global QUnit */
sap.ui.define(["uim/datasphere/composer/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Products", "it's"), "/Products('it''s')");
  });

  QUnit.test("JSON documents", function (assert) {
    assert.ok(models.isJson("") && models.isJson("{\"a\":1}") && models.isJson("[]"));
    assert.notOk(models.isJson("{a:1}") || models.isJson("5") || models.isJson("null"), "objects and lists only");
    assert.deepEqual(models.jsonList("[{\"code\":\"noRules\"}]"), [{ code: "noRules" }]);
    assert.deepEqual(models.jsonList([{ code: "x" }]), [{ code: "x" }], "the REST API delivers lists");
    assert.deepEqual(models.jsonList("not json"), []);
  });

  QUnit.test("schema of a data product", function (assert) {
    var rows = models.schemaRows("[{\"name\":\"mail\",\"dataType\":\"string\",\"required\":true}]");
    assert.deepEqual(rows, [{ name: "mail", dataType: "string", required: true, description: "" }]);
    rows.push({ name: " ", dataType: "number" }, { name: " birth ", dataType: "date", required: false, description: "Birthday" });
    assert.deepEqual(JSON.parse(models.schemaText(rows)), [{ name: "mail", dataType: "string", required: true },
      { name: "birth", dataType: "date", description: "Birthday" }], "empty rows are dropped");
    assert.strictEqual(models.schemaText([]), "");
  });

  QUnit.test("attributes of a record", function (assert) {
    assert.deepEqual(models.attributeRows("{\"b\":2,\"a\":\"x\",\"c\":{\"d\":1}}"),
      [{ name: "a", value: "x" }, { name: "b", value: "2" }, { name: "c", value: "{\"d\":1}" }], "sorted, objects as JSON");
    assert.deepEqual(models.attributeRows("[1]"), []);
    assert.deepEqual(models.attributeRows("broken"), []);
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["provider", "product", "rule", "config", "mapping", "ingest", "run", "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.mapping.delimiter, " ", "values are joined with a space by default");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/unificationModels").map(function (i) { return i.key; }),
      ["deterministic", "probabilistic"]);
    assert.strictEqual(view.getProperty("/lists/profileAttributes").length, 13);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(view.getProperty("/check/done"), false, "no check before it is asked for");
    assert.strictEqual(models.KPIS[0][0], "providers");
  });
});
