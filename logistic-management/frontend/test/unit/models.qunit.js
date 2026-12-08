/* global QUnit */
sap.ui.define(["uim/logistics/model/models", "uim/logistics/model/dialogs"], function (models, dialogs) {
  "use strict";

  QUnit.module("models");

  QUnit.test("forms and lists", function (assert) {
    var forms = models.emptyForms();
    Object.keys(dialogs).forEach(function (key) {
      assert.ok(forms[key], "form of dialog " + key);
    });
    assert.strictEqual(forms.carrier.transportModes, "road");
    assert.strictEqual(forms.deliveryItem.unit, "PC");
    assert.strictEqual(forms.user.roles, "Viewer");
    var view = models.createViewModel();
    assert.strictEqual(view.getProperty("/lists/transportModes").length, 5);
    assert.strictEqual(view.getProperty("/lists/deliveryStatuses")[0].key, "created");
    assert.deepEqual(models.list("a, b\nc"), ["a", "b", "c"]);
    assert.strictEqual(models.entityPath("Carriers", "it's"), "/Carriers('it''s')");
  });

  QUnit.test("numbers", function (assert) {
    assert.strictEqual(models.number("1,5"), 1.5);
    assert.strictEqual(models.number(" 12 "), 12);
    assert.strictEqual(models.number(""), undefined);
    assert.strictEqual(models.number(3), 3);
    assert.strictEqual(models.number("abc"), "abc", "invalid numbers are left to the backend to reject");
  });

  QUnit.test("status networks", function (assert) {
    assert.deepEqual(models.targets("SetFreightOrderStatus", "planned"), ["draft", "inTransit", "cancelled"]);
    assert.deepEqual(models.targets("SetDeliveryStatus", "packed"), ["shipped", "cancelled"]);
    assert.deepEqual(models.targets("SetWarehouseTaskStatus", "created"), ["queued", "inProgress", "cancelled"]);
    assert.deepEqual(models.targets("SetShipmentStatus", "delivered"), [], "final");
    assert.deepEqual(models.targets("SetNothing", "x"), []);
    models.LISTS.freightOrderStatuses.forEach(function (s) {
      models.targets("SetFreightOrderStatus", s).forEach(function (t) {
        assert.ok(models.LISTS.freightOrderStatuses.indexOf(t) >= 0, s + " → " + t);
      });
    });
  });
});
