/* global QUnit */
sap.ui.define(["uim/destination/model/dialogs", "uim/destination/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("destination: create compact, edit without the id, secrets write-only", function (assert) {
    var form = Object.assign(models.emptyForms().destination, { name: "ERP", url: "https://erp.example.com",
      authentication: "BasicAuthentication", user: "u", password: "Secret-1", fragments: "prod, de",
      properties: "sap-client=100\nldap.basedn=dc=a,dc=b" });
    var create = DIALOGS.destination.payload(form);
    assert.deepEqual(create.fragments, ["prod", "de"]);
    assert.deepEqual(create.properties, ["sap-client=100", "ldap.basedn=dc=a,dc=b"]);
    assert.strictEqual(create.password, "Secret-1");
    assert.notOk("id" in create || "clientId" in create || "hasPassword" in create, "empty and display values not sent");
    assert.strictEqual(DIALOGS.destination.patch(form), "");
    form.edit = true;
    form.id = "erp";
    form.password = "";
    form.description = "";
    var edit = DIALOGS.destination.payload(form);
    assert.strictEqual(DIALOGS.destination.patch(form), "erp");
    assert.notOk("id" in edit || "edit" in edit || "password" in edit, "an empty secret keeps the stored one");
    assert.strictEqual(edit.description, "", "an empty text clears the description");
  });

  QUnit.test("certificate: the kind is fixed, an empty content keeps the certificate", function (assert) {
    var form = Object.assign(models.emptyForms().certificate, { id: "c1", name: "erp.pem", kind: "keystore",
      format: "pem", content: "", edit: true });
    var p = DIALOGS.certificate.payload(form);
    assert.notOk("kind" in p || "content" in p || "password" in p);
    assert.strictEqual(p.format, "pem");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", plan: "free",
      adminPassword: "Initial-Password-1", maxDestinations: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxDestinations, 20);
    assert.notOk("maxCertificates" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxDestinations = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxDestinations, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("import and lookup", function (assert) {
    assert.strictEqual(DIALOGS["import"].action(), "ImportDestinations");
    assert.deepEqual(DIALOGS["import"].payload({ content: "[]", overwrite: true }), { content: "[]", overwrite: true });
    assert.strictEqual(DIALOGS.lookup.action(), "FindDestination");
    assert.deepEqual(DIALOGS.lookup.payload({ name: " ERP ", serviceInstance: "", fragment: "de", userToken: "" }),
      { name: "ERP", fragment: "de" });
    assert.ok(DIALOGS.lookup.keepOpen, "the result shows in the dialog");
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Lookup", description: "", edit: false }).scopes,
      ["Read", "Lookup"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
