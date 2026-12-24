sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * The operations of the tenant, newest first: deployments, updates,
   * undeployments and subscriptions with progress, log and result. A row
   * opens the operation; running ones can be aborted there.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.Operations", {
    onInit: function () {
      this.attachPage("operations", "navOperations", "", function () {
        this.onFilter();
      });
      this.followOperations("operations");
    },

    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        status: view.getProperty("/opStatus"),
        operationType: view.getProperty("/opType")
      });
      if (view.getProperty("/opActive") === "true") {
        filters.push(new Filter("active", FilterOperator.EQ, true));
      }
      this.applyFilters("operationsTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ opStatus: "", opType: "", opActive: "" }, this.onFilter);
    },

    onActiveToggle: function (event) {
      this.getModel("view").setProperty("/opActive", event.getParameter("pressed") ? "true" : "");
      this.onFilter();
    }
  });
});
