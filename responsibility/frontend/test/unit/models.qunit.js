/* global QUnit */
sap.ui.define(["uim/responsibility/model/models"], function (models) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    ["category", "teamType", "team", "member", "function", "context", "rule", "definition", "user", "role"]
      .forEach(function (key) {
        assert.ok(forms[key], key);
      });
    assert.strictEqual(forms.rule.ruleType, "teamBased");
    assert.strictEqual(forms.user.roles, "Viewer");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/ruleTypes").length, 4);
    assert.strictEqual(view.getProperty("/lists/memberRoles")[0].key, "responsible");
    assert.deepEqual(models.list("a, b\nc"), ["a", "b", "c"]);
    assert.strictEqual(models.entityPath("Teams", "it's"), "/Teams('it''s')");
  });

  QUnit.test("determination attributes", function (assert) {
    assert.strictEqual(models.attributes(" "), "");
    assert.strictEqual(models.attributes("{ \"region\": \"EMEA\" }"), "{\"region\":\"EMEA\"}");
    assert.throws(function () { models.attributes("[1]"); });
    assert.throws(function () { models.attributes("{region"); });
  });
});
