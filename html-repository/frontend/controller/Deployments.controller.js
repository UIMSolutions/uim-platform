sap.ui.define([
  "uim/htmlrepository/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The deployment history of the tenant (read only): deploy, rollback and
   * undeploy with the version change, failed attempts with their reason.
   * A row opens the application.
   */
  return BaseController.extend("uim.htmlrepository.controller.Deployments", {
    onInit: function () {
      this.attachPage("deployments", "navDeployments", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("deploymentsTable", this.eqFilters({
        status: view.getProperty("/depStatus"),
        operation: view.getProperty("/depOperation")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ depStatus: "", depOperation: "" }, this.onFilter);
    },

    onOpenApp: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("app", { id: row.appId, tab: "deployments" });
    }
  });
});
