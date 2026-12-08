/* global QUnit */
sap.ui.define(["uim/logistics/model/dialogs", "uim/logistics/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("master data payloads", function (assert) {
    var carrier = Object.assign(models.emptyForms().carrier, { name: "Rhein Cargo", code: "RHC",
      transportModes: "road, inlandWaterway" });
    var created = dialogs.carrier.payload(carrier);
    assert.deepEqual(created.transportModes, ["road", "inlandWaterway"]);
    assert.strictEqual(created.status, "active");
    assert.notOk("id" in created || "edit" in created || "city" in created, "empty values are left to the backend");
    var edited = dialogs.carrier.payload(Object.assign({}, carrier, { id: "rhc", edit: true, transportModes: "" }));
    assert.notOk("id" in edited, "the key is not patched");
    assert.notOk("status" in edited, "the carrier status changes via SetCarrierStatus only");
    assert.deepEqual(edited.transportModes, [], "an empty list clears on PATCH");
    assert.strictEqual(edited.city, "", "an empty text clears on PATCH");
  });

  QUnit.test("document payloads", function (assert) {
    var fo = Object.assign(models.emptyForms().freightOrder, { originLocationId: "a", destinationLocationId: "b",
      weightKg: "1200,5" });
    var created = dialogs.freightOrder.payload(fo);
    assert.strictEqual(created.weightKg, 1200.5);
    assert.notOk("volumeM3" in created || "number" in created, "empty number: next of the number range");
    var edited = dialogs.freightOrder.payload(Object.assign({}, fo, { id: "fo1", number: "FO-000001", edit: true }));
    assert.strictEqual(edited.volumeM3, 0, "an empty number is 0 on PATCH");
    assert.notOk("number" in edited, "document numbers are immutable");
    var item = dialogs.deliveryItem.payload(Object.assign(models.emptyForms().deliveryItem, { deliveryId: "d",
      productId: "P-1", quantity: "4" }));
    assert.deepEqual(item, { deliveryId: "d", productId: "P-1", quantity: 4, unit: "PC" });
    var task = dialogs.warehouseTask.payload(Object.assign(models.emptyForms().warehouseTask, { id: "t",
      warehouseOrderId: "wo", productId: "P-1", quantity: "2", edit: true }));
    assert.notOk("warehouseOrderId" in task, "the order of a task is immutable");
  });

  QUnit.test("action dialogs", function (assert) {
    var status = Object.assign(models.emptyForms().status, { action: "SetFreightOrderStatus", id: "fo1",
      status: "planned", message: "late" });
    assert.strictEqual(dialogs.status.action(status), "SetFreightOrderStatus");
    assert.deepEqual(dialogs.status.payload(status), { id: "fo1", status: "planned", message: "late" });
    status.action = "SetDeliveryStatus";
    assert.deepEqual(dialogs.status.payload(status), { id: "fo1", status: "planned" }, "only freight orders take a note");
    var confirm = Object.assign(models.emptyForms().confirm, { id: "t1", quantity: "9" });
    assert.strictEqual(dialogs.confirm.action(confirm), "ConfirmWarehouseTask");
    assert.deepEqual(dialogs.confirm.payload(confirm), { id: "t1", quantity: 9 });
  });
});
