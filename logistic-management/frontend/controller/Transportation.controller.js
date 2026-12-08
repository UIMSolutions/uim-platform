sap.ui.define([
  "uim/logistics/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Transportation (change: Plan; status: Execute, cancelling Plan): freight
   * orders from an origin to a destination with carrier, transport mode, load
   * and planned dates, and the shipments they carry. Freight orders can be
   * filtered by status and carrier, shipments by status and freight order.
   */
  return BaseController.extend("uim.logistics.controller.Transportation", {
    onInit: function () {
      this.attachPage("transportation", "navTransportation", "freightOrders", function () {
        this.onFreightOrderFilter();
        this.onShipmentFilter();
      });
    },

    onFreightOrderFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("freightOrdersTable", this.eqFilters({
        status: view.getProperty("/foStatus"),
        carrierId: view.getProperty("/foCarrier")
      }));
    },

    onClearFreightOrderFilters: function () {
      this.resetFilters({ foStatus: "", foCarrier: "" }, this.onFreightOrderFilter);
    },

    onShipmentFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("shipmentsTable", this.eqFilters({
        status: view.getProperty("/shipmentStatus"),
        freightOrderId: view.getProperty("/shipmentFreightOrder")
      }));
    },

    onClearShipmentFilters: function () {
      this.resetFilters({ shipmentStatus: "", shipmentFreightOrder: "" }, this.onShipmentFilter);
    },

    /** Row press or button: the shipments of the freight order. */
    onShowShipments: function (event) {
      var row = this.pressedRow(event, "freightOrdersTable");
      if (row) {
        this.resetFilters({ shipmentStatus: "", shipmentFreightOrder: row.id }, this.onShipmentFilter);
        this.getRouter().navTo("transportation", { tab: "shipments" });
      }
    },

    /** Row press or button: the deliveries of the shipment (deliveries page). */
    onShowDeliveries: function (event) {
      var row = this.pressedRow(event, "shipmentsTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/deliveryStatus", "");
        view.setProperty("/deliveryOverdue", false);
        view.setProperty("/deliveryShipment", row.id);
        this.getRouter().navTo("deliveries", { tab: "deliveries" });
      }
    },

    /** New shipments join the freight order of the shipment filter. */
    dialogPrefill: function (key) {
      var fo = this.getModel("view").getProperty("/shipmentFreightOrder");
      return key === "shipment" && fo ? { freightOrderId: fo } : {};
    }
  });
});
