/* global QUnit */
sap.ui.define(["uim/featureflags/model/dialogs", "uim/featureflags/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("flag: create compact, edit without the fixed members", function (assert) {
    var form = Object.assign(models.emptyForms().flag, { instanceId: "web-dev", name: "new-checkout", type: "string",
      variations: "classic\nnew\n", defaultVariation: "classic", offVariation: "classic", labels: "team:shop" });
    var create = DIALOGS.flag.payload(form);
    assert.deepEqual(create.variations, ["classic", "new"]);
    assert.deepEqual(create.labels, ["team:shop"]);
    assert.notOk("expiresAt" in create, "no expiry: left out");
    assert.notOk("variationList" in create, "form helper not sent");
    assert.strictEqual(DIALOGS.flag.patch(form), "");
    form.edit = true;
    form.id = "f1";
    form.expiresAt = new Date(2030, 0, 31);
    var edit = DIALOGS.flag.payload(form);
    assert.strictEqual(DIALOGS.flag.patch(form), "f1");
    assert.notOk("instanceId" in edit || "name" in edit || "type" in edit || "id" in edit || "state" in edit,
      "fixed members and the state are not patched");
    assert.strictEqual(edit.expiresAt, "2030-01-31T23:59:59Z");
    form.expiresAt = null;
    assert.strictEqual(DIALOGS.flag.payload(form).expiresAt, null, "an empty date clears the expiry");
  });

  QUnit.test("rule: only the members of its type", function (assert) {
    var form = Object.assign(models.emptyForms().rule, { flagId: "f1", name: "Beta", ruleType: "identifiers",
      identifiers: "ada, bob", variation: "true", attribute: "plan", values: "gold" });
    var p = DIALOGS.rule.payload(form);
    assert.deepEqual(p.identifiers, ["ada", "bob"]);
    assert.notOk(p.attribute || p.values, "attribute members dropped");
    assert.notOk("flagType" in p || "variationList" in p);
    form.ruleType = "attribute";
    form.operator = "in";
    form.values = "gold, platinum";
    p = DIALOGS.rule.payload(form);
    assert.deepEqual(p.values, ["gold", "platinum"]);
    assert.strictEqual(p.operator, "in");
    form.ruleType = "percentage";
    form.percentage = 25;
    form.edit = true;
    p = DIALOGS.rule.payload(form);
    assert.strictEqual(p.percentage, 25);
    assert.notOk("flagId" in p, "the flag of a rule is fixed");
  });

  QUnit.test("copy, role and user", function (assert) {
    assert.strictEqual(DIALOGS.copy.action(), "CopyFlag");
    assert.deepEqual(DIALOGS.copy.payload({ id: "f1", number: "x", instanceId: "web-prod" }), { id: "f1", instanceId: "web-prod" });
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Toggle", description: "", edit: false }).scopes,
      ["Read", "Toggle"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
