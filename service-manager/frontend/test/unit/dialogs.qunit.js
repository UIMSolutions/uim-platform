/* global QUnit */
sap.ui.define(["uim/servicemanager/model/dialogs", "uim/servicemanager/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("instance: create compact, the platform fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().instance, { name: "orders-db", offeringId: "o1", planId: "p1" });
    assert.deepEqual(DIALOGS.instance.payload(form), { name: "orders-db", planId: "p1", shared: false },
      "the offering follows from the plan, empty values are left to the backend");
    assert.strictEqual(DIALOGS.instance.patch(form), "");
    form = Object.assign(form, { id: "i1", edit: true, platformId: "cf", usable: false });
    assert.strictEqual(DIALOGS.instance.patch(form), "i1");
    assert.deepEqual(DIALOGS.instance.payload(form), { name: "orders-db", planId: "p1", parameters: "", shared: false, usable: false });
  });

  QUnit.test("broker: credentials are write-only, the failed state is not sent back", function (assert) {
    var form = Object.assign(models.emptyForms().broker, { id: "b1", name: "b", brokerUrl: "https://b.example", edit: true,
      hasCredentials: true, status: "registrationFailed" });
    var edit = DIALOGS.broker.payload(form);
    assert.notOk("credentials" in edit || "hasCredentials" in edit || "status" in edit || "id" in edit);
    form.status = "inactive";
    form.credentials = "u:p";
    edit = DIALOGS.broker.payload(form);
    assert.strictEqual(edit.status, "inactive");
    assert.strictEqual(edit.credentials, "u:p");
    form.edit = false;
    assert.notOk("status" in DIALOGS.broker.payload(form), "new brokers are active");
  });

  QUnit.test("label and operation", function (assert) {
    assert.deepEqual(DIALOGS.label.payload({ id: "l1", resourceType: "serviceInstance", resourceId: "i1", key: "env", value: "",
      edit: true }), { value: "" });
    assert.strictEqual(DIALOGS.failOperation.action(), "CompleteOperation");
    assert.deepEqual(DIALOGS.failOperation.payload({ id: "o1", number: "x", errorMessage: "timeout" }),
      { operationId: "o1", succeeded: false, errorMessage: "timeout" });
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
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Write", description: "", edit: false }).scopes,
      ["Read", "Write"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
