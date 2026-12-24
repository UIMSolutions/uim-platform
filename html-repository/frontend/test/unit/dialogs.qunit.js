/* global QUnit */
sap.ui.define(["uim/htmlrepository/model/dialogs", "uim/htmlrepository/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("host: create compact, the plan fixed afterwards, the size limit a number", function (assert) {
    var form = Object.assign(models.emptyForms().host, { name: "production", labels: "prod, eu", sizeLimitMb: "250" });
    var create = DIALOGS.host.payload(form);
    assert.deepEqual(create, { name: "production", plan: "app-host", sizeLimitMb: 250, labels: ["prod", "eu"] });
    assert.strictEqual(DIALOGS.host.patch(form), "");
    form = Object.assign(form, { id: "h1", edit: true, description: "", sizeLimitMb: "" });
    var edit = DIALOGS.host.payload(form);
    assert.strictEqual(DIALOGS.host.patch(form), "h1");
    assert.notOk("plan" in edit || "id" in edit || "edit" in edit, "fixed after the create");
    assert.strictEqual(edit.description, "", "empty texts clear optional values");
    assert.strictEqual(edit.sizeLimitMb, 0);
  });

  QUnit.test("app, version and route: fixed members and numbers", function (assert) {
    var app = DIALOGS.app.payload(Object.assign(models.emptyForms().app, { id: "a1", appHostId: "h1", name: "orders",
      title: "Orders", edit: true }));
    assert.notOk("appHostId" in app || "name" in app, "host and name are fixed");
    assert.strictEqual(app.title, "Orders");
    var version = Object.assign(models.emptyForms().version, { appId: "a1", appName: "orders", versionCode: "1.0.0" });
    assert.deepEqual(DIALOGS.version.payload(version), { appId: "a1", versionCode: "1.0.0", entryPoint: "index.html" });
    version.edit = true;
    version.id = "v1";
    assert.notOk("appId" in DIALOGS.version.payload(version) || "versionCode" in DIALOGS.version.payload(version));
    var route = DIALOGS.route.payload(Object.assign(models.emptyForms().route, { name: "Orders", source: "/orders",
      appId: "a1", priority: "5", enabled: false }));
    assert.strictEqual(route.priority, 5);
    assert.strictEqual(route.enabled, false);
    assert.strictEqual(route.csrfProtection, true);
  });

  QUnit.test("deploy, undeploy, copy and suspend actions", function (assert) {
    assert.strictEqual(DIALOGS.deploy.action(), "DeployApp");
    assert.deepEqual(DIALOGS.deploy.payload({ id: "a1", number: "orders", versionId: "v1", versionCode: "1.0.0", message: "",
      choices: [] }), { id: "a1", versionId: "v1" });
    assert.strictEqual(DIALOGS.undeploy.action(), "UndeployApp");
    assert.deepEqual(DIALOGS.copyVersion.payload({ id: "v1", number: "1.0.0", versionCode: " 1.1.0 " }),
      { id: "v1", versionCode: "1.1.0" });
    assert.strictEqual(DIALOGS.suspend.action(), "SuspendHost");
    assert.deepEqual(DIALOGS.suspend.payload({ id: "h1", number: "x", reason: "" }), { id: "h1" });
    assert.strictEqual(DIALOGS.upload.result, "afterUpload", "the upload is sent by the page");
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxApps: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxApps, 20);
    assert.notOk("maxUsers" in create || "maxAppHosts" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxApps = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxApps, 0, "cleared: back to the plan");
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
