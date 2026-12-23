/* global QUnit */
sap.ui.define(["uim/datasphere/composer/model/dialogs", "uim/datasphere/composer/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("catalog: create compact, the parent is fixed after the create", function (assert) {
    var form = Object.assign(models.emptyForms().provider, { name: "S/4", description: "" });
    var create = DIALOGS.provider.payload(form);
    assert.notOk("description" in create || "id" in create || "edit" in create, "empty values are left to the backend");
    assert.strictEqual(DIALOGS.provider.patch(form), "");
    form = Object.assign(models.emptyForms().mapping, { id: "m1", configId: "bp", sourceAttributeName: "Street",
      targetAttributeName: "street", sortOrder: "20", edit: true });
    DIALOGS.mapping.collect(form);
    var edit = DIALOGS.mapping.payload(form);
    assert.strictEqual(DIALOGS.mapping.patch(form), "m1");
    assert.strictEqual(edit.sortOrder, 20);
    assert.strictEqual(edit.delimiter, " ", "the space delimiter is sent");
    assert.notOk("configId" in edit || "id" in edit);
  });

  QUnit.test("data product: the schema is edited as rows", function (assert) {
    var form = Object.assign(models.emptyForms().product, { providerId: "s4", name: "BP",
      schema: "[{\"name\":\"id\",\"dataType\":\"string\"}]" });
    DIALOGS.product.fill(form);
    assert.strictEqual(form.schemaRows[0].name, "id");
    form.schemaRows.push({ name: "mail", dataType: "string", required: true });
    DIALOGS.product.collect(form);
    var p = DIALOGS.product.payload(form);
    assert.strictEqual(JSON.parse(p.schema).length, 2);
    assert.notOk("schemaRows" in p);
  });

  QUnit.test("rule and configuration: lists and numbers", function (assert) {
    var rule = DIALOGS.rule.payload(Object.assign(models.emptyForms().rule, { name: "Name", model: "probabilistic",
      identifierAttributes: "fullName, postalCode", matchThreshold: "85" }));
    assert.deepEqual(rule.identifierAttributes, ["fullName", "postalCode"]);
    assert.strictEqual(rule.matchThreshold, 85);
    assert.strictEqual(rule.priority, 100);
    var config = DIALOGS.config.payload(Object.assign(models.emptyForms().config, { dataProductId: "bp",
      disabledRuleIds: "phone", edit: true, id: "bp" }));
    assert.deepEqual(config.disabledRuleIds, ["phone"]);
    assert.notOk("dataProductId" in config, "the data product of a configuration is fixed");
  });

  QUnit.test("run and ingest", function (assert) {
    assert.strictEqual(DIALOGS.run.action(), "StartRun");
    assert.deepEqual(DIALOGS.run.payload({ name: " ", description: "", dataProductIds: "bp,accounts" }),
      { dataProductIds: "bp, accounts" });
    assert.strictEqual(DIALOGS.ingest.action(), "IngestRecords");
    assert.deepEqual(DIALOGS.ingest.payload({ dataProductId: "bp", records: " [] ", externalIdAttribute: "" }),
      { dataProductId: "bp", records: "[]" });
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxDataProducts: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxDataProducts, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxDataProducts = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxDataProducts, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Compose", description: "", edit: false }).scopes,
      ["Read", "Compose"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
