/* global QUnit */
sap.ui.define(["uim/solutionlifecycle/model/dialogs", "uim/solutionlifecycle/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("template: create compact, labels and target time", function (assert) {
    var form = Object.assign(models.emptyForms().template, { name: "Late delivery", labels: "procurement, supplier" });
    var create = DIALOGS.template.payload(form);
    assert.deepEqual(create.labels, ["procurement", "supplier"]);
    assert.strictEqual(create.resolutionHours, 24, "a number");
    assert.strictEqual(create.category, "custom");
    assert.notOk("description" in create || "id" in create || "edit" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.template.patch(form), "");
    form = Object.assign(form, { id: "t1", edit: true, labels: "", resolutionHours: "" });
    var edit = DIALOGS.template.payload(form);
    assert.strictEqual(DIALOGS.template.patch(form), "t1");
    assert.deepEqual(edit.labels, [], "empty clears the labels");
    assert.notOk("resolutionHours" in edit || "id" in edit, "empty keeps the target time");
  });

  QUnit.test("situation and rule: the template is fixed after the create", function (assert) {
    var form = Object.assign(models.emptyForms().situation, { situationTemplateId: "t1", situationTemplateName: "Late",
      name: "PO 1", contextData: "  {\"delayDays\": 2} " });
    var create = DIALOGS.situation.payload(form);
    assert.strictEqual(create.contextData, "{\"delayDays\": 2}");
    assert.notOk("situationTemplateName" in create || "severity" in create, "display only; empty severity: the template's");
    var edit = DIALOGS.situation.payload(Object.assign(form, { id: "s1", edit: true }));
    assert.notOk("situationTemplateId" in edit);
    var rule = Object.assign(models.emptyForms().rule, { situationTemplateId: "t1", actionId: "a1", name: "R",
      conditionField: "delayDays", conditionOperator: "always", conditionValue: "2", priority: "10", autoResolve: true });
    var r = DIALOGS.rule.payload(rule);
    assert.strictEqual(r.priority, 10);
    assert.ok(r.autoResolve);
    assert.notOk("conditionValue" in r || "conditionField" in r, "always compares nothing");
    rule = Object.assign(rule, { id: "r1", edit: true, conditionOperator: "isEmpty" });
    r = DIALOGS.rule.payload(rule);
    assert.strictEqual(r.conditionValue, "", "isEmpty has no value");
    assert.strictEqual(r.conditionField, "delayDays");
    assert.notOk("situationTemplateId" in r);
  });

  QUnit.test("action: flags and parameters", function (assert) {
    var a = DIALOGS.action.payload(Object.assign(models.emptyForms().action, { name: "Hook", actionType: "webhook",
      target: "https://x.example.com", parameters: " {} " }));
    assert.strictEqual(a.parameters, "{}");
    assert.strictEqual(a.requiresConfirmation, false);
    assert.strictEqual(a.status, "active");
  });

  QUnit.test("processing of situations", function (assert) {
    assert.strictEqual(DIALOGS.resolve.action(), "ResolveSituation");
    assert.deepEqual(DIALOGS.resolve.payload({ id: "s1", number: "x", actionId: "", message: "done" }),
      { id: "s1", message: "done" }, "no action");
    assert.deepEqual(DIALOGS.assign.payload({ id: "s1", number: "x", user: " ada " }), { id: "s1", user: "ada" });
    assert.deepEqual(DIALOGS.situationStatus.payload({ id: "s1", status: "inProgress", message: "", choices: [] }),
      { id: "s1", status: "inProgress" });
    assert.strictEqual(DIALOGS.escalate.action(), "EscalateSituation");
    assert.strictEqual(DIALOGS.dismiss.action(), "DismissSituation");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxSolutions: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxSolutions, 20);
    assert.notOk("maxUsers" in create || "maxSubscriptions" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxSolutions = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxSolutions, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Process", description: "", edit: false }).scopes,
      ["Read", "Deploy"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
