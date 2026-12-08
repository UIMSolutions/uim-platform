/* global QUnit */
sap.ui.define(["uim/featureflags/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and attributes", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("{\"a\":1,\"b\":2}\n\n x "), ["{\"a\":1,\"b\":2}", "x"], "JSON keeps its commas");
    assert.deepEqual(models.attributes("plan = gold, country=DE, bad"), ["plan=gold", "country=DE"]);
  });

  QUnit.test("numbers and dates", function (assert) {
    assert.strictEqual(models.number("1,5"), 1.5);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.endOfDay(new Date(2030, 5, 30)), "2030-06-30T23:59:59Z");
    assert.strictEqual(models.endOfDay(null), "");
    assert.strictEqual(models.entityPath("Flags", "it's"), "/Flags('it''s')");
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["instance", "flag", "rule", "copy", "user", "role"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.flag.variations, "true\nfalse");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/flagTypes").map(function (i) { return i.key; }),
      ["boolean", "string", "number", "json"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
  });
});
