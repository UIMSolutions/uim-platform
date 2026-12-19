/* global QUnit */
sap.ui.define(["uim/keystore/model/dialogs", "uim/keystore/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("keystore: create compact, owner per level, file and password write-only", function (assert) {
    var form = Object.assign(models.emptyForms().keystore, { name: "erp.p12", format: "p12", level: "account",
      applicationId: "left-over", content: "MIIK", password: "changeit", fileName: "erp.p12" });
    var create = DIALOGS.keystore.payload(form);
    assert.strictEqual(create.content, "MIIK");
    assert.strictEqual(create.password, "changeit");
    assert.notOk("applicationId" in create || "subscriptionId" in create, "the account level has no application");
    assert.notOk("fileName" in create || "hasPassword" in create || "id" in create, "display values are not sent");
    assert.strictEqual(DIALOGS.keystore.patch(form), "");
    form = Object.assign(models.emptyForms().keystore, { id: "erp", name: "erp.p12", level: "subscription",
      applicationId: "shop", subscriptionId: "acme", description: "", content: "", password: "", edit: true });
    var edit = DIALOGS.keystore.payload(form);
    assert.strictEqual(DIALOGS.keystore.patch(form), "erp");
    assert.notOk("content" in edit || "password" in edit || "id" in edit, "empty secrets keep the stored ones");
    assert.strictEqual(edit.subscriptionId, "acme");
    assert.strictEqual(edit.description, "", "an empty text clears the description");
  });

  QUnit.test("entry: the keystore is fixed, an empty content keeps it", function (assert) {
    var form = Object.assign(models.emptyForms().entry, { id: "e1", keystoreId: "erp", alias: "server", edit: true });
    var p = DIALOGS.entry.payload(form);
    assert.notOk("keystoreId" in p || "content" in p);
    assert.strictEqual(p.alias, "server");
    var create = DIALOGS.entry.payload(Object.assign(models.emptyForms().entry, { keystoreId: "erp", alias: "a",
      content: "-----BEGIN CERTIFICATE-----" }));
    assert.strictEqual(create.keystoreId, "erp");
  });

  QUnit.test("stored password: the value is write-only", function (assert) {
    var p = DIALOGS.keyPassword.payload(Object.assign(models.emptyForms().keyPassword, { id: "p", alias: "smtp",
      value: "", edit: true }));
    assert.notOk("value" in p, "empty keeps the value");
    assert.strictEqual(DIALOGS.keyPassword.payload(Object.assign(models.emptyForms().keyPassword,
      { alias: "smtp", value: "s3cret" })).value, "s3cret");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxKeystores: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxKeystores, 20);
    assert.notOk("maxEntries" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxKeystores = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxKeystores, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("lookup and reading a password", function (assert) {
    assert.strictEqual(DIALOGS.lookup.action(), "ResolveKeystore");
    assert.deepEqual(DIALOGS.lookup.payload({ name: " erp.p12 ", accountId: "", applicationId: "shop", subscriptionId: "" }),
      { name: "erp.p12", applicationId: "shop" });
    assert.ok(DIALOGS.lookup.keepOpen, "the result shows in the dialog");
    assert.strictEqual(DIALOGS.readPassword.action(), "ReadPassword");
    assert.deepEqual(DIALOGS.readPassword.payload({ alias: "smtp ", accountId: "", applicationId: "" }), { alias: "smtp" });
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Lookup", description: "", edit: false }).scopes,
      ["Read", "Lookup"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
