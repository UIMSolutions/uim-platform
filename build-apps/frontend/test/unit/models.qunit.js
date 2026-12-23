/* global QUnit */
sap.ui.define(["uim/buildapps/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Applications", "it's"), "/Applications('it''s')");
  });

  QUnit.test("build targets, JSON documents", function (assert) {
    assert.deepEqual(models.targetsOf("web"), ["web"]);
    assert.deepEqual(models.targetsOf("mobile"), ["ios", "android"]);
    assert.strictEqual(models.targetsOf("webAndMobile").length, 4);
    assert.ok(models.isJson("") && models.isJson("{\"a\":1}") && models.isJson("[]"));
    assert.notOk(models.isJson("{a:1}") || models.isJson("5") || models.isJson("null"), "objects and lists only");
    assert.deepEqual(models.jsonList("[{\"code\":\"noPages\"}]"), [{ code: "noPages" }]);
    assert.deepEqual(models.jsonList("not json"), []);
  });

  QUnit.test("fields of an entity", function (assert) {
    assert.deepEqual(JSON.parse(models.fieldsText([{ name: " id ", type: "text", required: true },
      { name: "", type: "text" }, { name: "due", type: "date", required: false, label: "Due" }])),
    [{ name: "id", type: "text", required: true }, { name: "due", type: "date", label: "Due" }],
    "empty rows are dropped, further attributes kept");
    assert.strictEqual(models.fieldsText([]), "");
  });

  QUnit.test("component tree of a page", function (assert) {
    var nodes = models.treeNodes("[{\"component\":\"container\",\"children\":[{\"component\":\"text\",\"props\":{\"text\":\"Hi\"}}]}]");
    assert.strictEqual(nodes[0].text, "container");
    assert.deepEqual(nodes[0].nodes, [{ text: "text", info: "Hi", nodes: [] }]);
    assert.deepEqual(models.treeNodes("broken"), []);
    assert.strictEqual(models.treeNodes({ component: "card" }).length, 1);
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["application", "page", "component", "entity", "connection", "flow", "member", "build", "deploy", "user", "role", "tenant"]
      .forEach(function (key) {
        assert.ok(forms[key], key + " form");
      });
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/buildStates").map(function (i) { return i.key; }),
      ["notBuilt", "succeeded", "failed"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(view.getProperty("/app/canEdit"), false, "no rights before the application is loaded");
    assert.strictEqual(models.KPIS[0][0], "applications");
  });
});
