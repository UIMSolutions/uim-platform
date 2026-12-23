/* global QUnit */
sap.ui.define(["uim/privatelink/model/dialogs", "uim/privatelink/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("instance: create compact, provider and resource fixed afterwards", function (assert) {
    var form = Object.assign(models.emptyForms().instance, { name: "orders-db", resourceId: "/subscriptions/1/providers/x",
      region: "westeurope", labels: "prod, sql" });
    var create = DIALOGS.instance.payload(form);
    assert.deepEqual(create.labels, ["prod", "sql"]);
    assert.strictEqual(create.iaasProvider, "azure");
    assert.notOk("description" in create || "id" in create || "edit" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.instance.patch(form), "");
    form = Object.assign(form, { id: "i1", edit: true, labels: "" });
    var edit = DIALOGS.instance.payload(form);
    assert.strictEqual(DIALOGS.instance.patch(form), "i1");
    assert.deepEqual(edit.labels, [], "empty clears the labels");
    assert.notOk("iaasProvider" in edit || "resourceId" in edit || "id" in edit);
  });

  QUnit.test("endpoint and binding: the instance is fixed, the port is a number", function (assert) {
    var form = Object.assign(models.emptyForms().endpoint, { serviceInstanceId: "i1", serviceInstanceName: "orders-db",
      name: "pe", port: "1433" });
    var create = DIALOGS.endpoint.payload(form);
    assert.strictEqual(create.port, 1433);
    assert.notOk("serviceInstanceName" in create, "display only");
    form = Object.assign(form, { id: "e1", edit: true, port: "" });
    var edit = DIALOGS.endpoint.payload(form);
    assert.strictEqual(edit.port, 0, "cleared");
    assert.notOk("serviceInstanceId" in edit);
    var binding = Object.assign(models.emptyForms().binding, { id: "b1", serviceInstanceId: "i1", applicationId: "app",
      name: "app-orders", edit: true });
    var p = DIALOGS.binding.payload(binding);
    assert.notOk("serviceInstanceId" in p || "applicationId" in p);
    assert.strictEqual(p.name, "app-orders");
  });

  QUnit.test("approval workflow", function (assert) {
    assert.strictEqual(DIALOGS.approve.action(), "ApproveEndpoint");
    assert.deepEqual(DIALOGS.approve.payload({ id: "e1", number: "pe", privateIpAddress: " 10.0.0.4 ", hostname: "",
      port: "443", providerEndpointId: "", message: "" }), { id: "e1", privateIpAddress: "10.0.0.4", port: 443 });
    assert.deepEqual(DIALOGS.reject.payload({ id: "e1", number: "pe", message: "wrong subscription" }),
      { id: "e1", message: "wrong subscription" });
    assert.deepEqual(DIALOGS.endpointStatus.payload({ id: "e1", status: "ready", message: "", choices: [] }),
      { id: "e1", status: "ready" });
    assert.strictEqual(DIALOGS.suspend.action(), "SuspendInstance");
    assert.deepEqual(DIALOGS.suspend.payload({ id: "i1", number: "x", reason: "" }), { id: "i1" });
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
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Bind", description: "", edit: false }).scopes,
      ["Read", "Bind"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
