/* global QUnit */
sap.ui.define(["uim/customeridentity/model/dialogs", "uim/customeridentity/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("command: create compact, edit without id and catalog", function (assert) {
    var form = Object.assign(models.emptyForms().command, { catalogId: "ops", name: "Restart", labels: "a, b",
      timeoutSeconds: "" });
    var create = DIALOGS.command.payload(form);
    assert.notOk("id" in create, "empty id: derived from the name");
    assert.deepEqual(create.labels, ["a", "b"]);
    assert.strictEqual(create.timeoutSeconds, 600, "empty timeout: the default");
    assert.strictEqual(DIALOGS.command.patch(form), "");
    form.id = "restart";
    form.edit = true;
    var edit = DIALOGS.command.payload(form);
    assert.notOk("id" in edit || "catalogId" in edit || "edit" in edit);
    assert.strictEqual(DIALOGS.command.patch(form), "restart");
  });

  QUnit.test("execute, decision and event", function (assert) {
    assert.strictEqual(DIALOGS.execute.action(), "ExecuteCommand");
    assert.deepEqual(DIALOGS.execute.payload({ commandId: "echo", inputSetId: "", input: " text=hi \n\n n=2", note: " ",
      number: "Echo", parameters: [] }), { commandId: "echo", input: "text=hi\nn=2" });
    assert.deepEqual(DIALOGS.decision.payload({ id: "x1", decision: "reject", note: "too many", number: "", message: "" }),
      { id: "x1", decision: "reject", note: "too many" });
    assert.deepEqual(DIALOGS.event.payload({ eventType: " alert.down ", source: "", data: "{}" }),
      { eventType: "alert.down", data: "{}" });
  });

  QUnit.test("schedule, trigger and service account", function (assert) {
    var once = DIALOGS.schedule.payload(Object.assign(models.emptyForms().schedule, { name: "Nightly", commandId: "echo",
      kind: "once", runAt: "2027-01-01T06:00:00Z", input: "text=a\ntext2=b" }));
    assert.notOk("cron" in once, "a once schedule has no cron");
    assert.deepEqual(once.input, ["text=a", "text2=b"]);
    var trigger = DIALOGS.trigger.payload(Object.assign(models.emptyForms().trigger, { name: "Down", eventType: "alert.*",
      commandId: "echo", inputMapping: "text=$(.event.data.app)" }));
    assert.deepEqual(trigger.inputMapping, ["text=$(.event.data.app)"]);
    assert.strictEqual(trigger.active, true);
    var account = DIALOGS.account.payload(Object.assign(models.emptyForms().account, { name: "CI" }));
    assert.deepEqual(account.scopes, ["Read", "Execute"]);
    assert.strictEqual(DIALOGS.account.createdResult, "showSecret", "the secret is shown once");
  });

  QUnit.test("tenant: limits empty → the plan's quota", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxCommands: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxCommands, 20);
    assert.notOk("maxSchedules" in create, "empty: the plan's quota");
    form.edit = true;
    form.adminPassword = "";
    form.maxCommands = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxCommands, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Execute", description: "", edit: false }).scopes,
      ["Read", "Execute"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
