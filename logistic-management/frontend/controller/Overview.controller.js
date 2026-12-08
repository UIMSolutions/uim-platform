sap.ui.define([
  "uim/logistics/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant, the open deliveries (overdue first), demo content and housekeeping. */
  return BaseController.extend("uim.logistics.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Execute" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it, with the matching filter. */
    onKpiPress: function (event) {
      var source = event.getSource();
      var view = this.getModel("view");
      var filters = {
        openFreightOrders: { foStatus: "", foCarrier: "" },
        freightOrdersInTransit: { foStatus: "inTransit", foCarrier: "" },
        overdueDeliveries: { deliveryStatus: "", deliveryShipment: "", deliveryOverdue: true },
        openDeliveries: { deliveryStatus: "", deliveryShipment: "", deliveryOverdue: false },
        openWarehouseTasks: { taskStatus: "", taskOrder: "" },
        confirmedTasksLast24h: { taskStatus: "confirmed", taskOrder: "" },
        activeCarriers: { carrierStatus: "active" },
        warehouses: { locationType: "warehouse" }
      }[source.data("kpi")] || {};
      Object.keys(filters).forEach(function (path) { view.setProperty("/" + path, filters[path]); });
      this.getRouter().navTo(source.data("target"), { tab: source.data("tab") });
    },

    /** An open delivery: its items. */
    onOpenDelivery: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getModel("view").setProperty("/itemDelivery", row.id);
      this.getRouter().navTo("deliveries", { tab: "items" });
    },

    onAllDeliveries: function () {
      var view = this.getModel("view");
      view.setProperty("/deliveryStatus", "");
      view.setProperty("/deliveryShipment", "");
      view.setProperty("/deliveryOverdue", false);
      this.getRouter().navTo("deliveries", { tab: "deliveries" });
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.carriers, r.locations, r.freightOrders, r.shipments, r.deliveries, r.deliveryItems,
            r.warehouseOrders, r.warehouseTasks]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries, r.cancelledDocuments]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
