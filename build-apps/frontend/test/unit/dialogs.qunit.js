/* global QUnit */
sap.ui.define(["uim/buildapps/model/dialogs", "uim/buildapps/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("application and content: create compact, the application of the content is fixed", function (assert) {
    var form = Object.assign(models.emptyForms().application, { name: "Field Service", description: "" });
    var create = DIALOGS.application.payload(form);
    assert.deepEqual(create.supportedLanguages, ["en", "de"]);
    assert.notOk("description" in create || "id" in create || "edit" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.application.patch(form), "");
    form = Object.assign(models.emptyForms().page, { id: "orders", applicationId: "fs", name: "Orders", sortOrder: "2",
      componentTree: "", edit: true });
    var edit = DIALOGS.page.payload(form);
    assert.strictEqual(DIALOGS.page.patch(form), "orders");
    assert.strictEqual(edit.sortOrder, 2);
    assert.strictEqual(edit.componentTree, "", "an empty document clears it");
    assert.notOk("applicationId" in edit || "id" in edit);
  });

  QUnit.test("entity: the fields are edited as rows", function (assert) {
    var form = Object.assign(models.emptyForms().entity, { applicationId: "fs", name: "Order",
      fields: "[{\"name\":\"id\",\"type\":\"number\"}]" });
    DIALOGS.entity.fill(form);
    assert.strictEqual(form.fieldRows[0].type, "number");
    form.fieldRows.push({ name: "due", type: "date", required: true });
    DIALOGS.entity.collect(form);
    var p = DIALOGS.entity.payload(form);
    assert.strictEqual(JSON.parse(p.fields).length, 2);
    assert.notOk("fieldRows" in p);
  });

  QUnit.test("connection: empty credentials keep the stored ones", function (assert) {
    var form = Object.assign(models.emptyForms().connection, { id: "s4", applicationId: "fs", name: "S4", edit: true,
      hasCredentials: true });
    var p = DIALOGS.connection.payload(form);
    assert.notOk("credentials" in p || "hasCredentials" in p);
    form.credentials = "user:secret";
    assert.strictEqual(DIALOGS.connection.payload(form).credentials, "user:secret");
  });

  QUnit.test("build and deploy", function (assert) {
    assert.strictEqual(DIALOGS.build.action(), "StartBuild");
    assert.deepEqual(DIALOGS.build.payload({ applicationId: "fs", appType: "web", buildTarget: "web", name: "", description: "",
      version: "1.0.0", buildConfig: "" }), { applicationId: "fs", buildTarget: "web", version: "1.0.0" });
    assert.deepEqual(DIALOGS.deploy.payload({ id: "b", name: "x", deployUrl: " " }), { id: "b" });
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxApplications: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxApplications, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxApplications = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxApplications, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Build", description: "", edit: false }).scopes,
      ["Read", "Build"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
