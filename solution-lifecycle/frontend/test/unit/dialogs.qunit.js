/* global QUnit */
sap.ui.define(["uim/solutionlifecycle/model/dialogs", "uim/solutionlifecycle/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("archive: create compact, the content is fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().archive, { fileName: "shop.mtar", mtaId: "com.example.shop",
      mtaVersion: "1.0.0", fileSizeBytes: "2048", descriptor: "  {\"ID\": \"com.example.shop\"} ", targetPlatforms: "CF, KYMA" });
    var create = DIALOGS.archive.payload(form);
    assert.deepEqual(create.targetPlatforms, ["CF", "KYMA"]);
    assert.strictEqual(create.fileSizeBytes, 2048, "a number");
    assert.strictEqual(create.descriptor, "{\"ID\": \"com.example.shop\"}");
    assert.notOk("checksum" in create || "id" in create || "edit" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.archive.patch(form), "");
    form = Object.assign(form, { id: "a1", edit: true, description: "" });
    assert.strictEqual(DIALOGS.archive.patch(form), "a1");
    assert.deepEqual(Object.keys(DIALOGS.archive.payload(form)).sort(), ["description", "fileName", "targetPlatforms"]);
  });

  QUnit.test("lifecycle: each dialog starts an operation", function (assert) {
    assert.strictEqual(DIALOGS.deploy.action(), "DeployMta");
    assert.strictEqual(DIALOGS.deploy.result, "onOperationStarted");
    assert.deepEqual(DIALOGS.deploy.payload(Object.assign(models.emptyForms().deploy, { archiveId: "a1", spaceId: " dev " })),
      { archiveId: "a1", solutionType: "standard", spaceId: "dev" });
    assert.strictEqual(DIALOGS.update.action(), "UpdateMta");
    assert.deepEqual(DIALOGS.update.payload({ id: "s1", number: "x", current: "1.0.0", archiveId: "a2",
      extensionDescriptor: " {} " }), { id: "s1", archiveId: "a2", extensionDescriptor: "{}" });
    assert.strictEqual(DIALOGS.subscribe.action(), "SubscribeMta");
    assert.deepEqual(DIALOGS.subscribe.payload({ number: "x", mtaVersion: "1", providerTenantId: "p", providerMtaId: "m",
      providerSpaceId: "", extensionDescriptor: "" }), { providerTenantId: "p", providerMtaId: "m" });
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
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Deploy", description: "", edit: false }).scopes,
      ["Read", "Deploy"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
