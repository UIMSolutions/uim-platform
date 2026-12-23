/* global QUnit */
sap.ui.define(["uim/dms/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Documents", "it's"), "/Documents('it''s')");
  });

  QUnit.test("entities and their details", function (assert) {
    assert.strictEqual(models.entityOf("document").route, "documents");
    assert.strictEqual(models.entityOf("repository").dialog, "repository");
    assert.strictEqual(models.entityOf("tenant"), undefined);
    assert.deepEqual(models.detailMembers({ "@odata.context": "x", id: "a", tenantId: "t", repositoryId: "c", repositoryName: "Corporate",
      folderId: "", tagsText: "legal", lastError: "down", contentFileId: "f1", description: null, versionCount: 0, checkedOut: false }),
      ["id", "repositoryName", "tagsText", "versionCount", "checkedOut"], "names instead of ids, nothing empty, no internals");
  });

  QUnit.test("forms, filters and the view model", function (assert) {
    var forms = models.emptyForms();
    ["repository", "folder", "document", "permission", "checkin", "upload", "user", "role", "tenant"]
      .forEach(function (key) { assert.ok(forms[key], key + " form"); });
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/repositoryTypes").length, 7);
    assert.deepEqual(view.getProperty("/lists/documentStates").map(function (i) { return i.key; }), ["draft", "active", "obsolete", "archived"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    Object.keys(models.ENTITIES).forEach(function (set) {
      assert.ok(view.getProperty("/filters/" + models.ENTITIES[set].route), set + " has filters");
    });
  });
});
