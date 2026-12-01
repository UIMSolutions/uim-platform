/* global QUnit */
sap.ui.define(["uim/uiflexibility/model/models", "uim/uiflexibility/model/dialogs"], function (models, dialogs) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists and JSON", function (assert) {
    assert.deepEqual(models.lines("a\n b\n\n"), ["a", "b"]);
    assert.deepEqual(models.list("EndUser, KeyUser"), ["EndUser", "KeyUser"]);
    assert.strictEqual(models.compactJson("{\n \"a\": 1\n}"), "{\"a\":1}");
    assert.strictEqual(models.compactJson("[1]"), null, "arrays are no contents");
    assert.strictEqual(models.compactJson("{x"), null);
    assert.strictEqual(models.compactJson(""), "{}");
    assert.strictEqual(models.entityPath("Changes", "it's"), "/Changes('it''s')");
  });

  QUnit.test("every dialog has an empty form", function (assert) {
    var forms = models.emptyForms();
    Object.keys(dialogs).forEach(function (key) {
      assert.ok(forms[key], key);
    });
  });

  QUnit.test("payloads: create compact, update without immutable members", function (assert) {
    var form = Object.assign(models.emptyForms().change, { applicationId: "sales", selector: "x", content: "{ \"a\" : 1 }",
      dependentSelectors: "a\nb" });
    var created = dialogs.change.payload(form);
    assert.strictEqual(created.content, "{\"a\":1}");
    assert.deepEqual(created.dependentSelectors, ["a", "b"]);
    assert.notOk("userId" in created, "empty optional members are left out");
    form.edit = true;
    form.id = "c1";
    var changed = dialogs.change.payload(form);
    assert.notOk("layer" in changed || "applicationId" in changed || "id" in changed);
    assert.strictEqual(dialogs.change.patch(form), "c1");
  });
});
