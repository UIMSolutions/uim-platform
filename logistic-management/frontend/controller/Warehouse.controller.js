sap.ui.define([
  "uim/logistics/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Task types that end in a destination bin (the confirmation may name another one). */
  var NEEDS_DESTINATION = ["putaway", "transfer"];

  /**
   * Warehouse (change: Plan; task status and confirmation: Execute):
   * warehouse orders of a warehouse or distribution center, usually for a
   * delivery, and their tasks (picking, packing, putaway, transfer,
   * counting) with bins and quantities. Releasing an order queues its tasks;
   * confirming tasks completes the order. Confirmed quantities that differ
   * from the planned ones are shown as differences.
   */
  return BaseController.extend("uim.logistics.controller.Warehouse", {
    onInit: function () {
      this.attachPage("warehouse", "navWarehouse", "orders", function () {
        this.onOrderFilter();
        this.onTaskFilter();
      });
    },

    onOrderFilter: function () {
      this.applyFilters("warehouseOrdersTable", this.eqFilters({ status: this.getModel("view").getProperty("/woStatus") }));
    },

    onClearOrderFilters: function () {
      this.resetFilters({ woStatus: "" }, this.onOrderFilter);
    },

    onTaskFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("warehouseTasksTable", this.eqFilters({
        status: view.getProperty("/taskStatus"),
        warehouseOrderId: view.getProperty("/taskOrder")
      }));
    },

    onClearTaskFilters: function () {
      this.resetFilters({ taskStatus: "", taskOrder: "" }, this.onTaskFilter);
    },

    /** Row press or button: the tasks of the warehouse order. */
    onShowTasks: function (event) {
      var row = this.pressedRow(event, "warehouseOrdersTable");
      if (row) {
        this.resetFilters({ taskStatus: "", taskOrder: row.id }, this.onTaskFilter);
        this.getRouter().navTo("warehouse", { tab: "tasks" });
      }
    },

    /** Confirm the selected task: the planned quantity and destination bin are proposed. */
    onConfirmTask: function (event) {
      var row = this.selectedObject(event.getSource().data("table"));
      if (!row) {
        return;
      }
      if (["confirmed", "cancelled"].indexOf(row.status) >= 0) {
        this.toast("noTransition", [row.number, this.formatter.enumText.call(this, row.status)]);
        return;
      }
      this.openDialog("confirm", {
        id: row.id, number: row.number, productId: [row.productId, row.productDescription].filter(Boolean).join(" · "),
        plannedQuantity: row.quantity, quantity: String(row.quantity), unit: row.unit,
        destinationBin: row.destinationBin || "", needsBin: NEEDS_DESTINATION.indexOf(row.taskType) >= 0
      });
    },

    /** New tasks join the warehouse order of the task filter. */
    dialogPrefill: function (key) {
      var order = this.getModel("view").getProperty("/taskOrder");
      return key === "warehouseTask" && order ? { warehouseOrderId: order } : {};
    }
  });
});
