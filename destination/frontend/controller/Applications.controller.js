sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The application inventory, riskiest first: filters (environment, risk),
   * create, edit and delete (Configure), scan and component import (Scan).
   * A row opens the application with its components, findings and scans.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.Applications", {
    onInit: function () {
      this.attachPage("applications", "navApplications", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("applicationsTable", this.eqFilters({
        environment: view.getProperty("/appEnvironment"),
        riskLevel: view.getProperty("/appRisk")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ appEnvironment: "", appRisk: "" }, this.onFilter);
    },

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.id });
    },

    onScan: function () {
      var row = this.selectedObject("applicationsTable");
      if (row) {
        this.runScan(row).catch(function () { /* shown */ });
      }
    },

    onImport: function () {
      var row = this.selectedObject("applicationsTable");
      if (row) {
        this.openImport(row);
      }
    },

    /** Deleting an application deletes its components, findings, scans and exceptions. */
    onDeleteApplication: function () {
      var context = this.selected("applicationsTable");
      if (!context) {
        return;
      }
      var app = context.getObject();
      this.confirm("confirmDeleteApplication", [app.name, app.componentCount || 0]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
