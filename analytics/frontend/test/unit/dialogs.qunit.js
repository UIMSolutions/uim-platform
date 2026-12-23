/* global QUnit */
sap.ui.define(["uim/analytics/model/dialogs", "uim/analytics/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("connection: create compact, the type is fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().connection, { name: "HANA Sales", connectionType: "hana",
      sourceSystem: "HDB", url: "hdb://db:30015" });
    var create = DIALOGS.connection.payload(form);
    assert.strictEqual(create.connectionType, "hana");
    assert.notOk("description" in create || "technicalUser" in create || "edit" in create || "id" in create,
      "empty values are left to the backend");
    assert.strictEqual(DIALOGS.connection.patch(form), "");
    Object.assign(form, { id: "hana-sales", edit: true });
    var edit = DIALOGS.connection.payload(form);
    assert.strictEqual(DIALOGS.connection.patch(form), "hana-sales");
    assert.notOk("connectionType" in edit || "id" in edit, "immutable members are not sent");
    assert.strictEqual(edit.description, "", "an empty text clears the value");
  });

  QUnit.test("connection: required fields follow type and authentication", function (assert) {
    var form = models.emptyForms().connection;
    assert.deepEqual(DIALOGS.connection.required(form), ["name", "sourceSystem", "url"]);
    form.connectionType = "file";
    assert.deepEqual(DIALOGS.connection.required(form), ["name", "sourceSystem"]);
    form.authentication = "basic";
    assert.deepEqual(DIALOGS.connection.required(form), ["name", "sourceSystem", "technicalUser"]);
  });

  QUnit.test("asset: dimensions, measures and tags as lists", function (assert) {
    var form = Object.assign(models.emptyForms().asset, { name: "Revenue", kind: "model",
      dimensions: "Region, Product", measures: "Revenue", tags: "" });
    var create = DIALOGS.asset.payload(form);
    assert.deepEqual(create.dimensions, ["Region", "Product"]);
    assert.deepEqual(create.measures, ["Revenue"]);
    assert.notOk("tags" in create, "an empty list is left out on create");
    form.edit = true;
    form.id = "revenue";
    assert.deepEqual(DIALOGS.asset.payload(form).tags, [], "an empty list is cleared on change");
  });

  QUnit.test("copy: the CopyAsset action", function (assert) {
    assert.strictEqual(DIALOGS.copy.action(), "CopyAsset");
    assert.deepEqual(DIALOGS.copy.payload({ id: "a", name: "b" }), { id: "a", name: "b" });
    assert.strictEqual(DIALOGS.copy.result, "showCopied");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxAssets: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxAssets, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxAssets = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxAssets, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Publish", description: "", edit: false }).scopes,
      ["Read", "Publish"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
