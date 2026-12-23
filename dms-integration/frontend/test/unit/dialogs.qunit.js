/* global QUnit */
sap.ui.define(["uim/dms/model/dialogs", "uim/dms/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("repository: create compact, the type is fixed afterwards, capacity in MB", function (assert) {
    var form = Object.assign(models.emptyForms().repository, { name: "Corporate", capacityMb: "5",
      allowedMimeTypes: "application/pdf, image/png" });
    var create = DIALOGS.repository.payload(form);
    assert.strictEqual(create.repositoryType, "managed");
    assert.strictEqual(create.capacityLimitBytes, 5 * 1048576);
    assert.deepEqual(create.allowedMimeTypes, ["application/pdf", "image/png"]);
    assert.notOk("description" in create || "capacityMb" in create || "edit" in create || "id" in create,
      "empty values are left to the backend");
    assert.strictEqual(DIALOGS.repository.patch(form), "");
    Object.assign(form, { id: "corporate", edit: true, capacityMb: "" });
    var edit = DIALOGS.repository.payload(form);
    assert.strictEqual(DIALOGS.repository.patch(form), "corporate");
    assert.notOk("repositoryType" in edit || "id" in edit, "immutable members are not sent");
    assert.strictEqual(edit.capacityLimitBytes, 0, "cleared: unlimited");
    assert.strictEqual(edit.description, "", "an empty text clears the value");
  });

  QUnit.test("repository: connected ones need an address, a technical user and a CMIS version", function (assert) {
    var form = models.emptyForms().repository;
    assert.deepEqual(DIALOGS.repository.required(form), ["name"]);
    form.repositoryType = "sharepoint";
    assert.deepEqual(DIALOGS.repository.required(form), ["name", "externalUrl", "technicalUser"]);
    form.name = "SP";
    assert.strictEqual(DIALOGS.repository.payload(form).cmisVersion, "1.1", "a CMIS version by default");
  });

  QUnit.test("document: tags as a list, the repository is fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().document, { name: "MSA", tags: "legal, acme" });
    var create = DIALOGS.document.payload(form);
    assert.deepEqual(create.tags, ["legal", "acme"]);
    assert.notOk("repositoryId" in create, "empty: the default repository");
    Object.assign(form, { id: "msa", edit: true, tags: "" });
    var edit = DIALOGS.document.payload(form);
    assert.deepEqual(edit.tags, [], "an empty list is cleared on change");
    assert.notOk("repositoryId" in edit);
  });

  QUnit.test("permission: one target, everyone without principal", function (assert) {
    var form = Object.assign(models.emptyForms().permission, { repositoryId: "corp", folderId: "legal", documentId: "x",
      principalType: "everyone", principalId: "bob" });
    assert.deepEqual(DIALOGS.permission.required(form), ["repositoryId", "folderId"]);
    var create = DIALOGS.permission.payload(form);
    assert.strictEqual(create.folderId, "legal");
    assert.notOk("documentId" in create || "principalId" in create || "target" in create);
    form.target = "document";
    form.principalType = "role";
    assert.deepEqual(DIALOGS.permission.required(form), ["repositoryId", "documentId", "principalId"]);
  });

  QUnit.test("check-in and upload", function (assert) {
    assert.strictEqual(DIALOGS.checkin.action(), "CheckInDocument");
    assert.deepEqual(DIALOGS.checkin.payload({ id: "a", major: true, comment: "v2" }), { id: "a", major: true, comment: "v2" });
    assert.strictEqual(DIALOGS.checkin.result, "showCheckedIn");
    assert.strictEqual(DIALOGS.upload.custom, "uploadContent");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxDocuments: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxDocuments, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxDocuments = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxDocuments, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Write", description: "", edit: false }).scopes,
      ["Read", "Write"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
