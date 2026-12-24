/* global QUnit */
sap.ui.define(["uim/snowflake/model/dialogs", "uim/snowflake/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("account and warehouse: create compact, change without the fixed account", function (assert) {
    var account = DIALOGS.account.payload(Object.assign(models.emptyForms().account, { name: "Main", region: "aws-eu-central-1" }));
    assert.deepEqual(account, { name: "Main", region: "aws-eu-central-1" }, "empty values are left to the backend");
    var form = Object.assign(models.emptyForms().warehouse, { accountId: "main", name: "WH", autoSuspend: "0", autoResume: false });
    var create = DIALOGS.warehouse.payload(form);
    assert.strictEqual(create.autoSuspend, 0, "0 is a value");
    assert.strictEqual(create.autoResume, false);
    assert.strictEqual(create.accountId, "main");
    assert.strictEqual(DIALOGS.warehouse.patch(form), "");
    var edit = DIALOGS.warehouse.payload(Object.assign(form, { id: "w1", accountName: "Main", edit: true }));
    assert.strictEqual(DIALOGS.warehouse.patch(form), "w1");
    assert.strictEqual(edit.comment, "", "empty texts clear the stored value");
    assert.notOk("accountId" in edit || "accountName" in edit || "id" in edit || "edit" in edit);
  });

  QUnit.test("Snowflake role and request", function (assert) {
    var role = DIALOGS.snowflakeRole.payload(Object.assign(models.emptyForms().snowflakeRole, { accountId: "main", name: "R",
      privileges: "USAGE, CREATE TABLE" }));
    assert.deepEqual(role.privileges, ["USAGE", "CREATE TABLE"]);
    var request = DIALOGS.request.payload(Object.assign(models.emptyForms().request, { accountName: "Marketing" }));
    assert.deepEqual(request, { accountName: "Marketing" }, "the account name of a request is sent");
  });

  QUnit.test("operations and states", function (assert) {
    assert.strictEqual(DIALOGS.fail.action(), "FailRequest");
    assert.deepEqual(DIALOGS.fail.payload({ id: "q", number: "x", errorMessage: "no" }), { id: "q", errorMessage: "no" });
    assert.deepEqual(DIALOGS.complete.payload({ id: "q", number: "x", resultAccountId: "" }), { id: "q" }, "creates the account");
    assert.deepEqual(DIALOGS.enroll.payload({ id: "c", number: "x", bdcTenantId: "bdc" }), { id: "c", bdcTenantId: "bdc" });
    var state = { id: "s", set: "Shares", status: "error" };
    assert.strictEqual(DIALOGS.state.set(state), "Shares");
    assert.deepEqual(DIALOGS.state.payload(state), { status: "error" });
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxAccounts: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxAccounts, 20);
    assert.notOk("maxUsers" in create || "maxWarehouses" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxAccounts = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxAccounts, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Operate", description: "", edit: false }).scopes,
      ["Read", "Operate"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
