/* global QUnit */
sap.ui.define(["uim/keystore/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("lists, lines and numbers", function (assert) {
    assert.deepEqual(models.list("a, b;c\nd"), ["a", "b", "c", "d"]);
    assert.deepEqual(models.lines("a=1,2\n\n b=3 "),
      ["a=1,2", "b=3"], "lines keep their commas");
    assert.strictEqual(models.number("250"), 250);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number("x"), "x");
    assert.strictEqual(models.entityPath("Keystores", "it's"), "/Keystores('it''s')");
  });

  QUnit.test("formats of files", function (assert) {
    assert.strictEqual(models.formatOf("erp.PFX"), "p12");
    assert.strictEqual(models.formatOf("trust.jks"), "jks");
    assert.strictEqual(models.formatOf("server.crt"), "pem");
    assert.strictEqual(models.formatOf("notes.txt"), "");
    assert.ok(models.isBinary("jceks") && !models.isBinary("pem"));
  });

  QUnit.test("forms and the view model", function (assert) {
    var forms = models.emptyForms();
    ["keystore", "entry", "keyPassword", "lookup", "readPassword", "user", "role", "tenant"].forEach(function (key) {
      assert.ok(forms[key], key + " form");
    });
    assert.strictEqual(forms.keystore.level, "account");
    var view = models.createViewModel();
    assert.deepEqual(view.getProperty("/lists/levels").map(function (i) { return i.key; }),
      ["account", "application", "subscription"]);
    assert.strictEqual(view.getProperty("/notifications/unread"), 0);
    assert.strictEqual(models.KPIS[0][0], "keystores");
  });
});
