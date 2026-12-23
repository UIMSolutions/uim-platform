/* global QUnit */
sap.ui.define(["uim/analytics/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Assets", "it's"), "/Assets('it''s')");
  });

  QUnit.test("entities and their details", function (assert) {
    assert.strictEqual(models.entityOf("asset").route, "assets");
    assert.strictEqual(models.entityOf("connection").dialog, "connection");
    assert.strictEqual(models.entityOf("tenant"), undefined);
    assert.deepEqual(models.detailMembers({ "@odata.context": "x", id: "a", tenantId: "t", connectionId: "c", connectionName: "HANA",
      folder: "", tagsText: "kpi", lastError: "down", dimensionsText: null, version: 0, isPublic: false }),
      ["id", "connectionName", "tagsText", "version", "isPublic"], "names instead of ids, nothing empty, no error text");
  });

  QUnit.test("forms, filters and the view model", function (assert) {
    var forms = models.emptyForms();
    ["connection", "asset", "copy", "user", "role", "tenant"]
      .forEach(function (key) { assert.ok(forms[key], key + " form"); });
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/connectionTypes").length, 7);
    assert.deepEqual(view.getProperty("/lists/assetStates").map(function (i) { return i.key; }), ["draft", "published", "archived"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    Object.keys(models.ENTITIES).forEach(function (set) {
      assert.ok(view.getProperty("/filters/" + models.ENTITIES[set].route), set + " has filters");
    });
  });
});
