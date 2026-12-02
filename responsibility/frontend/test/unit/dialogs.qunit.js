/* global QUnit */
sap.ui.define(["uim/responsibility/model/dialogs", "uim/responsibility/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("payloads", function (assert) {
    var cluster = Object.assign(models.emptyForms().cluster, { id: "etl", workspaceId: "ws", name: "ETL", tags: "team=bi, env=dev",
      numWorkers: "4" });
    var created = dialogs.cluster.payload(cluster);
    assert.deepEqual(created.tags, ["team=bi", "env=dev"]);
    assert.strictEqual(created.numWorkers, 4);
    assert.notOk("edit" in created);
    var edited = dialogs.cluster.payload(Object.assign({}, cluster, { edit: true }));
    assert.notOk("id" in edited, "the key is not patched");
    assert.notOk("workspaceId" in edited, "immutable members are not patched");
    var table = dialogs.table.payload(Object.assign(models.emptyForms().table, { workspaceId: "ws", tableName: "orders",
      columns: "amount DECIMAL(15,2)\nid BIGINT" }));
    assert.deepEqual(table.columns, ["amount DECIMAL(15,2)", "id BIGINT"]);
    var resize = dialogs.resize.payload(Object.assign(models.emptyForms().resize, { id: "etl", name: "ETL", numWorkers: "6" }));
    assert.deepEqual(resize, { id: "etl", numWorkers: 6 });
    assert.strictEqual(dialogs.runJob.action, "RunJob");
    assert.deepEqual(dialogs.runJob.payload({ id: "j", name: "J", parameters: "", edit: false }), { id: "j" });
  });
});
