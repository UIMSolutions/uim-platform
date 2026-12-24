sap.ui.define([
  "uim/htmlrepository/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The HTML5 applications of the tenant: filters (state, visibility, app
   * host), full-text search, create, edit, deploy, undeploy and delete
   * (Deploy). A row opens the application with its versions, files,
   * deployments and routes.
   */
  return BaseController.extend("uim.htmlrepository.controller.Apps", {
    onInit: function () {
      this.attachPage("apps", "navApps", "", function () {
        this.loadHostChoices();
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("appsTable", this.eqFilters({
        status: view.getProperty("/appStatus"),
        visibility: view.getProperty("/appVisibility"),
        appHostId: view.getProperty("/appHost")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ appStatus: "", appVisibility: "", appHost: "" }, this.onFilter);
    },

    onOpenApp: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("app", { id: row.id });
    }
  });
});
