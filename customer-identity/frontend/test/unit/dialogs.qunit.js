/* global QUnit */
sap.ui.define(["uim/customeridentity/model/dialogs", "uim/customeridentity/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("customer: create compact, edit without id; the password is write-only", function (assert) {
    var form = Object.assign(models.emptyForms().customer, { email: "ada@example.com", firstName: "Ada",
      segments: "vip, eu" });
    var create = DIALOGS.customer.payload(form);
    assert.notOk("id" in create || "password" in create || "phone" in create, "empty values: the backend defaults");
    assert.deepEqual(create.segments, ["vip", "eu"]);
    assert.strictEqual(DIALOGS.customer.patch(form), "");
    form.id = "c1";
    form.edit = true;
    var edit = DIALOGS.customer.payload(form);
    assert.notOk("id" in edit || "edit" in edit || "password" in edit, "empty password keeps the stored one");
    assert.strictEqual(edit.phone, "", "PATCH clears optional values");
    assert.strictEqual(DIALOGS.customer.patch(form), "c1");
  });

  QUnit.test("customer care actions", function (assert) {
    assert.strictEqual(DIALOGS.lock.action(), "LockCustomer");
    assert.deepEqual(DIALOGS.lock.payload({ id: "c1", number: "Ada", reason: " fraud " }), { id: "c1", reason: "fraud" });
    assert.strictEqual(DIALOGS.consentDecision.action({ grant: false }), "WithdrawConsent");
    assert.deepEqual(DIALOGS.consentDecision.payload({ customerId: "c1", statementId: "newsletter", grant: true, note: "",
      number: "" }), { customerId: "c1", statementId: "newsletter" });
    assert.strictEqual(DIALOGS.revoke.result, "showRevoked");
  });

  QUnit.test("provider, policy and application", function (assert) {
    var provider = DIALOGS.provider.payload(Object.assign(models.emptyForms().provider, { name: "Google",
      attributeMapping: "given_name=firstName\n department = data.department " }));
    assert.deepEqual(provider.scopes, ["openid", "email", "profile"]);
    assert.deepEqual(provider.attributeMapping, ["given_name=firstName", "department = data.department"]);
    assert.notOk("clientSecret" in provider, "empty secret: not sent");
    var edit = DIALOGS.provider.payload(Object.assign(models.emptyForms().provider, { id: "google", name: "Google",
      edit: true }));
    assert.notOk("providerType" in edit || "clientSecret" in edit, "the type is fixed, the secret kept");
    var policy = DIALOGS.policy.payload(Object.assign(models.emptyForms().policy, { name: "Strict",
      passwordMinLength: "14", minimumAge: "" }));
    assert.strictEqual(policy.passwordMinLength, 14);
    assert.notOk("minimumAge" in policy, "empty: the default");
    var account = DIALOGS.account.payload(Object.assign(models.emptyForms().account, { name: "Shop" }));
    assert.deepEqual(account.scopes, ["Read", "Authenticate"]);
    assert.strictEqual(DIALOGS.account.createdResult, "showSecret", "the secret is shown once");
  });

  QUnit.test("tenant: limits empty → the plan's quota", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxCustomers: "20000" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxCustomers, 20000);
    assert.notOk("maxApplications" in create, "empty: the plan's quota");
    form.edit = true;
    form.adminPassword = "";
    form.maxCustomers = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxCustomers, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Support", description: "", edit: false }).scopes,
      ["Read", "Support"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
