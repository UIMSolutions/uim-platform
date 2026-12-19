/* global QUnit */
sap.ui.define(["uim/integrationsuite/model/dialogs", "uim/integrationsuite/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("package: tags as a list, id derived from the name", function (assert) {
    var create = DIALOGS["package"].payload(Object.assign(models.emptyForms()["package"], { name: "Orders", tags: "sales, erp" }));
    assert.notOk("id" in create, "empty id: derived from the name");
    assert.deepEqual(create.tags, ["sales", "erp"]);
    assert.strictEqual(create.status, "draft");
  });

  QUnit.test("flow: steps per line, timeout as a number, package fixed after the create", function (assert) {
    var form = Object.assign(models.emptyForms().flow, { packageId: "orders", name: "Order to ERP",
      steps: "Content Modifier\nRouter, by country", timeoutSeconds: "30" });
    var create = DIALOGS.flow.payload(form);
    assert.deepEqual(create.steps, ["Content Modifier", "Router, by country"], "steps keep their commas");
    assert.strictEqual(create.timeoutSeconds, 30);
    assert.notOk("mappingId" in create, "no mapping: not sent");
    form.id = "order-to-erp";
    form.edit = true;
    form.timeoutSeconds = "";
    var edit = DIALOGS.flow.payload(form);
    assert.notOk("packageId" in edit || "id" in edit || "edit" in edit, "immutable members are not sent");
    assert.strictEqual(edit.timeoutSeconds, 0, "cleared: the backend's default");
    assert.strictEqual(edit.mappingId, "", "an emptied mapping is cleared");
    assert.strictEqual(DIALOGS.flow.patch(form), "order-to-erp");
  });

  QUnit.test("runtime: test message and event", function (assert) {
    assert.strictEqual(DIALOGS.send.action(), "SendMessage");
    assert.deepEqual(DIALOGS.send.payload({ flowId: "f", number: "F", payload: "{}", sender: " shop ", correlationId: "" }),
      { flowId: "f", payload: "{}", sender: "shop", channel: "ui" });
    assert.strictEqual(DIALOGS.send.result, "showSent");
    assert.strictEqual(DIALOGS.publish.action(), "PublishEvent");
    assert.deepEqual(DIALOGS.publish.payload({ topic: " sales/order/created ", payload: "" }), { topic: "sales/order/created" });
    assert.strictEqual(DIALOGS.publish.result, "showPublished");
  });

  QUnit.test("API proxy and product", function (assert) {
    var proxy = DIALOGS.apiProxy.payload(Object.assign(models.emptyForms().apiProxy, { name: "Orders", basePath: "/v1/orders",
      targetEndpoint: "https://x" }));
    assert.deepEqual(proxy.policies, ["verifyApiKey", "quota"]);
    var product = DIALOGS.apiProduct.payload(Object.assign(models.emptyForms().apiProduct, { name: "Sales",
      apiProxyIds: "orders, invoices", quotaPerMinute: "600", isPublic: true }));
    assert.deepEqual(product.apiProxyIds, ["orders", "invoices"]);
    assert.strictEqual(product.quotaPerMinute, 600);
    assert.strictEqual(product.isPublic, true);
  });

  QUnit.test("queue, subscription and partner", function (assert) {
    var queue = DIALOGS.queue.payload(Object.assign(models.emptyForms().queue, { name: "Orders", maxMessages: "" }));
    assert.notOk("maxMessages" in queue, "empty: the backend's default");
    assert.strictEqual(queue.retentionHours, 168);
    var sub = DIALOGS.subscription.payload(Object.assign(models.emptyForms().subscription, { name: "All orders",
      queueId: "orders", topicPattern: "sales/order/*" }));
    assert.strictEqual(sub.topicPattern, "sales/order/*");
    var partner = DIALOGS.partner.payload(Object.assign(models.emptyForms().partner, { name: "ACME", agreements: "ORDERS, INVOIC" }));
    assert.deepEqual(partner.agreements, ["ORDERS", "INVOIC"]);
    assert.strictEqual(partner.active, true);
  });

  QUnit.test("webhook, service account and tenant: limits empty → the plan's quota", function (assert) {
    var hook = DIALOGS.webhook.payload(Object.assign(models.emptyForms().webhook, { name: "Ops", url: "https://x" }));
    assert.deepEqual(hook.events, ["message.failed", "flow.deploymentFailed"]);
    var account = DIALOGS.account.payload(Object.assign(models.emptyForms().account, { name: "Shop" }));
    assert.deepEqual(account.scopes, ["Read", "Operate"]);
    assert.strictEqual(DIALOGS.account.createdResult, "showSecret", "the secret is shown once");
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxFlows: "50" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxFlows, 50);
    assert.notOk("maxApiProxies" in create, "empty: the plan's quota");
    form.edit = true;
    form.adminPassword = "";
    form.maxFlows = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxFlows, 0, "cleared: back to the plan");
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
