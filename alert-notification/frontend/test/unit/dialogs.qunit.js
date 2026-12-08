/* global QUnit */
sap.ui.define(["uim/alertnotification/model/dialogs", "uim/alertnotification/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("catalog and provisioning payloads", function (assert) {
    var plan = Object.assign(models.emptyForms().plan, { name: "Standard 2 GB", code: "STD-2G", memoryMb: "2048",
      hyperscalers: "aws, gcp" });
    var created = dialogs.plan.payload(plan);
    assert.deepEqual(created.hyperscalers, ["aws", "gcp"]);
    assert.strictEqual(created.memoryMb, 2048);
    assert.strictEqual(created.status, "available");
    assert.notOk("id" in created || "edit" in created || "description" in created, "empty values are left to the backend");
    var edited = dialogs.plan.payload(Object.assign({}, plan, { id: "std-2g", edit: true, hyperscalers: "" }));
    assert.notOk("id" in edited, "the key is not patched");
    assert.notOk("status" in edited, "the plan status changes via SetPlanStatus only");
    assert.deepEqual(edited.hyperscalers, [], "an empty list clears on PATCH");

    var instance = Object.assign(models.emptyForms().instance, { name: "cache", planId: "trial", region: "eu10" });
    var create = dialogs.instance.payload(instance);
    assert.notOk("memoryMb" in create || "maxConnections" in create, "empty: the limits of the plan");
    assert.strictEqual(create.tlsEnabled, true);
    var patch = dialogs.instance.payload(Object.assign({}, instance, { id: "cache", edit: true, memoryMb: "64" }));
    assert.strictEqual(patch.memoryMb, 64);
    assert.strictEqual(patch.maxConnections, 0, "an empty number is 0 (the plan's) on PATCH");
    assert.notOk("name" in patch || "region" in patch || "hyperscaler" in patch, "name and location are immutable");
  });

  QUnit.test("connectivity and data payloads", function (assert) {
    var rule = dialogs.accessRule.payload(Object.assign(models.emptyForms().accessRule, { instanceId: "i",
      cidr: "10.0.0.0/8" }));
    assert.deepEqual(rule, { instanceId: "i", cidr: "10.0.0.0/8", action: "allow", priority: 100, status: "active" });
    var binding = dialogs.binding.payload(Object.assign(models.emptyForms().binding, { id: "b", instanceId: "i",
      name: "web", edit: true }));
    assert.notOk("instanceId" in binding || "name" in binding, "the instance and name of a binding are immutable");
    assert.strictEqual(binding.expiresAt, "", "an empty expiry clears it");
    var key = dialogs.cacheEntry.payload(Object.assign(models.emptyForms().cacheEntry, { instanceId: "i", key: "k",
      value: "v", ttlSeconds: "60" }));
    assert.deepEqual(key, { instanceId: "i", key: "k", entryType: "string", value: "v", ttlSeconds: 60 });
    var keyPatch = dialogs.cacheEntry.payload(Object.assign(models.emptyForms().cacheEntry, { id: "e", instanceId: "i",
      key: "k", value: "w", edit: true }));
    assert.notOk("key" in keyPatch || "instanceId" in keyPatch, "the key itself is immutable");
    assert.strictEqual(keyPatch.ttlSeconds, 0, "no TTL: persistent");
  });

  QUnit.test("action dialogs", function (assert) {
    var status = Object.assign(models.emptyForms().status, { action: "SetInstanceStatus", id: "i", status: "stopped",
      message: "maintenance" });
    assert.strictEqual(dialogs.status.action(status), "SetInstanceStatus");
    assert.deepEqual(dialogs.status.payload(status), { id: "i", status: "stopped", message: "maintenance" });
    status.action = "SetPlanStatus";
    assert.deepEqual(dialogs.status.payload(status), { id: "i", status: "stopped" }, "plans take no note");
    var check = Object.assign(models.emptyForms().checkAccess, { instanceId: "i", address: " 10.1.2.3 " });
    assert.strictEqual(dialogs.checkAccess.action(check), "CheckAccess");
    assert.deepEqual(dialogs.checkAccess.payload(check), { instanceId: "i", address: "10.1.2.3" });
    assert.strictEqual(dialogs.checkAccess.result, "showAccessDecision");
  });
});
