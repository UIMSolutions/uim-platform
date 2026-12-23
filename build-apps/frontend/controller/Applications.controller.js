sap.ui.define([
  "uim/buildapps/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The applications of the tenant: filters (type, status, build state),
   * full-text search, create, edit and delete (Design) and build (Build).
   * The rights also depend on the role in the project of the application;
   * a row opens the application.
   */
  return BaseController.extend("uim.buildapps.controller.Applications", {
    onInit: function () {
      this.attachPage("applications", "navApplications", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("applicationsTable", this.eqFilters({
        appType: view.getProperty("/appType"),
        status: view.getProperty("/appStatus"),
        buildState: view.getProperty("/appState")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ appType: "", appStatus: "", appState: "" }, this.onFilter);
    },

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.id });
    },

    onBuildSelected: function () {
      var row = this.selectedObject("applicationsTable");
      if (row) {
        this.openBuildDialog(row);
      }
    }
  });
});
