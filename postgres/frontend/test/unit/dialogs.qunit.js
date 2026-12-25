/* global QUnit */
sap.ui.define(["uim/postgres/model/dialogs", "uim/postgres/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("instance: create compact, change without what is fixed", function (assert) {
    var form = Object.assign(models.emptyForms().instance, { name: "Orders", region: "eu-central-1", memoryGb: "8" });
    var create = DIALOGS.instance.payload(form);
    assert.strictEqual(create.memoryGb, 8, "numbers are sent as numbers");
    assert.strictEqual(create.multiAz, false, "false is a value");
    assert.notOk("host" in create || "description" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.instance.patch(form), "");
    var edit = DIALOGS.instance.payload(Object.assign(form, { id: "orders", edit: true }));
    assert.strictEqual(DIALOGS.instance.patch(form), "orders");
    assert.strictEqual(edit.description, "", "empty texts clear the stored value");
    assert.notOk("region" in edit || "hyperscaler" in edit || "id" in edit || "edit" in edit, "an instance does not move");
  });

  QUnit.test("binding: the expiry is the end of a day", function (assert) {
    var form = Object.assign(models.emptyForms().binding, { instanceId: "orders", name: "shop", appId: "shop" });
    assert.notOk("expiresAt" in DIALOGS.binding.payload(form), "no day: never");
    form.expiry = "2027-01-31";
    assert.strictEqual(DIALOGS.binding.payload(form).expiresAt, "2027-01-31T23:59:59Z");
    Object.assign(form, { id: "b", instanceName: "Orders", edit: true, expiresAt: "2027-01-31T10:00:00Z" });
    var same = DIALOGS.binding.payload(form);
    assert.notOk("expiresAt" in same || "expiry" in same, "an unchanged day keeps the stored time");
    assert.notOk("instanceId" in same || "instanceName" in same || "appId" in same, "fixed after the create");
    form.expiry = "";
    assert.strictEqual(DIALOGS.binding.payload(form).expiresAt, null, "cleared: never");
  });

  QUnit.test("what belongs to an instance", function (assert) {
    var user = DIALOGS.databaseUser.payload(Object.assign(models.emptyForms().databaseUser, { instanceId: "orders",
      username: "app", roles: "readonly, replication" }));
    assert.deepEqual(user, { instanceId: "orders", username: "app", roles: ["readonly", "replication"] });
    var window = DIALOGS.maintenanceWindow.payload(Object.assign(models.emptyForms().maintenanceWindow, {
      instanceId: "orders", startHourUtc: "0" }));
    assert.strictEqual(window.startHourUtc, 0, "0 is a value");
    var settings = DIALOGS.configuration.payload(Object.assign(models.emptyForms().configuration, { id: "c",
      instanceId: "orders", auditLogLevels: "", edit: true }));
    assert.deepEqual(settings.auditLogLevels, [], "an empty list clears the stored one");
  });

  QUnit.test("operations and states", function (assert) {
    assert.strictEqual(DIALOGS.activateInstance.action(), "ActivateInstance");
    assert.deepEqual(DIALOGS.activateInstance.payload({ id: "i", number: "x", host: "db.example.com" }),
      { id: "i", host: "db.example.com" });
    assert.deepEqual(DIALOGS.runBackup.payload({ id: "b", number: "x", errorMessage: "" }), { id: "b" }, "succeeded");
    assert.deepEqual(DIALOGS.runBackup.payload({ id: "b", number: "x", errorMessage: "no" }), { id: "b", errorMessage: "no" });
    var state = { id: "s", set: "Extensions", status: "failed" };
    assert.strictEqual(DIALOGS.state.set(state), "Extensions");
    assert.deepEqual(DIALOGS.state.payload(state), { status: "failed" });
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxInstances: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxInstances, 20);
    assert.notOk("maxUsers" in create || "maxBindings" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxInstances = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxInstances, 0, "cleared: back to the plan");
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
