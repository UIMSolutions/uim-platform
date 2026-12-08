sap.ui.define([
  "uim/logistics/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * Deliveries (change: Plan; status: Execute, cancelling Plan): inbound and
   * outbound deliveries of a location with partner, planned date and the
   * shipment that carries them, and their items. Deliveries can be filtered
   * by status, shipment and "overdue"; items by delivery. A delivery hands
   * its picking to a warehouse order.
   */
  return BaseController.extend("uim.logistics.controller.Deliveries", {
    onInit: function () {
      this.attachPage("deliveries", "navDeliveries", "deliveries", function () {
        this.onDeliveryFilter();
        this.onItemFilter();
      });
    },

    onDeliveryFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        status: view.getProperty("/deliveryStatus"),
        shipmentId: view.getProperty("/deliveryShipment")
      });
      if (view.getProperty("/deliveryOverdue")) {
        filters.push(new Filter("overdue", FilterOperator.EQ, true));
      }
      this.applyFilters("deliveriesTable", filters);
    },

    onClearDeliveryFilters: function () {
      this.resetFilters({ deliveryStatus: "", deliveryOverdue: false, deliveryShipment: "" }, this.onDeliveryFilter);
    },

    onItemFilter: function () {
      this.applyFilters("itemsTable", this.eqFilters({ deliveryId: this.getModel("view").getProperty("/itemDelivery") }));
    },

    onClearItemFilters: function () {
      this.resetFilters({ itemDelivery: "" }, this.onItemFilter);
    },

    /** Row press or button: the items of the delivery. */
    onShowItems: function (event) {
      var row = this.pressedRow(event, "deliveriesTable");
      if (row) {
        this.resetFilters({ itemDelivery: row.id }, this.onItemFilter);
        this.getRouter().navTo("deliveries", { tab: "items" });
      }
    },

    /** A warehouse order for the selected delivery (its location is the default warehouse). */
    onCreateWarehouseOrder: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (row) {
        this.openDialog("warehouseOrder", { deliveryId: row.id, description: row.description || row.number });
      }
    },

    /** New items join the delivery of the item filter. */
    dialogPrefill: function (key) {
      var delivery = this.getModel("view").getProperty("/itemDelivery");
      return key === "deliveryItem" && delivery ? { deliveryId: delivery } : {};
    }
  });
});
