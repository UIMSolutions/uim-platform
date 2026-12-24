sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * The solutions of the tenant: filters (state, type, busy, update
   * available), full-text search and their lifecycle: deploy, update
   * (Deploy) and undeploy (Manage). A row opens the solution.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.Solutions", {
    onInit: function () {
      this.attachPage("solutions", "navSolutions", "", function () {
        this.onFilter();
      });
      this.followOperations("solutions");
    },

    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        status: view.getProperty("/solStatus"),
        solutionType: view.getProperty("/solType")
      });
      if (view.getProperty("/solBusy") === "true") {
        filters.push(new Filter("busy", FilterOperator.EQ, true));
      }
      if (view.getProperty("/solUpdate") === "true") {
        filters.push(new Filter("updateVersion", FilterOperator.NE, ""));
      }
      this.applyFilters("solutionsTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ solStatus: "", solType: "", solBusy: "", solUpdate: "" }, this.onFilter);
    },

    onUpdateToggle: function (event) {
      this.getModel("view").setProperty("/solUpdate", event.getParameter("pressed") ? "true" : "");
      this.onFilter();
    },

    onBusyToggle: function (event) {
      this.getModel("view").setProperty("/solBusy", event.getParameter("pressed") ? "true" : "");
      this.onFilter();
    },

    onUpdateSolution: function () {
      var row = this.selectedObject("solutionsTable");
      if (row) {
        this.openUpdate(row);
      }
    },

    onUndeploySolution: function () {
      var row = this.selectedObject("solutionsTable");
      if (row) {
        this.undeploy(row);
      }
    }
  });
});
