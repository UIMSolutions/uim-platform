/* global QUnit */
sap.ui.define(["uim/abap/model/dialogs", "uim/abap/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("program: create compact with the source; name and type fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().program, { name: "ZUIM_HELLO", title: "", programType: "report",
      sourceCode: "REPORT zuim_hello.", fileName: "zuim_hello.abap" });
    var create = DIALOGS.program.payload(form);
    assert.strictEqual(create.sourceCode, "REPORT zuim_hello.");
    assert.notOk("title" in create, "empty values are left to the backend");
    assert.notOk("fileName" in create || "edit" in create || "id" in create, "display values are not sent");
    assert.strictEqual(DIALOGS.program.patch(form), "");
    form = Object.assign(models.emptyForms().program, { id: "hello", name: "ZUIM_HELLO", programType: "report",
      title: "", packageName: "ZUIM", sourceCode: "stale", edit: true });
    var edit = DIALOGS.program.payload(form);
    assert.strictEqual(DIALOGS.program.patch(form), "hello");
    assert.notOk("name" in edit || "programType" in edit || "sourceCode" in edit || "id" in edit,
      "name and type are fixed, the source is saved on the program page");
    assert.strictEqual(edit.title, "", "an empty text clears the title");
    assert.strictEqual(edit.packageName, "ZUIM");
  });

  QUnit.test("compile: ad-hoc source, the result stays in the dialog", function (assert) {
    assert.strictEqual(DIALOGS.compile.action(), "Compile");
    assert.ok(DIALOGS.compile.keepOpen && DIALOGS.compile.result === "showAdHoc");
    assert.deepEqual(DIALOGS.compile.payload({ sourceCode: "REPORT z.", programType: "report", programName: " ",
      checkOnly: true }), { sourceCode: "REPORT z.", programType: "report", checkOnly: true });
    assert.strictEqual(DIALOGS.compile.payload({ sourceCode: "x", programType: "report", programName: "",
      checkOnly: "" }).checkOnly, false, "always a boolean");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxPrograms: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxPrograms, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxPrograms = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxPrograms, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Compile", description: "", edit: false }).scopes,
      ["Read", "Compile"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
