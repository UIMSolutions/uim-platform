sap.ui.define([
  "uim/automationpilot/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The executions of the tenant (newest first): filters, approve or
   * reject a waiting step (four eyes), cancel, retry, publish an event
   * (Execute) and delete (Configure). A row opens the execution with its
   * steps, input and outputs.
   */
  return BaseController.extend("uim.automationpilot.controller.Executions", {
    onInit: function () {
      this.attachPage("executions", "navExecutions", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("executionsTable", this.eqFilters({
        commandId: view.getProperty("/exeCommand"),
        status: view.getProperty("/exeStatus"),
        trigger: view.getProperty("/exeTrigger")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ exeStatus: "", exeTrigger: "", exeCommand: "" }, this.onFilter);
    },

    onOpenExecution: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("execution", { id: row.id });
    },

    onRowDecision: function (event) {
      var row = this.selectedObject("executionsTable");
      if (row) {
        if (row.status !== "waiting") {
          this.toast("notWaiting");
          return;
        }
        this.openDecision(row, event.getSource().data("decision"));
      }
    },

    onRowCancel: function () {
      var row = this.selectedObject("executionsTable");
      if (row) {
        this.openCancel(row);
      }
    },

    onRowRetry: function () {
      var row = this.selectedObject("executionsTable");
      if (row) {
        this.retryExecution(row);
      }
    }
  });
});
