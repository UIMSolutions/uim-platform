sap.ui.define([
  "uim/buildapps/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The builds of the tenant (newest first): filters (application, target,
   * result, deployment), start a build (Build), bundle download. A row
   * opens the build with its findings and log.
   */
  return BaseController.extend("uim.buildapps.controller.Builds", {
    onInit: function () {
      this.attachPage("builds", "navBuilds", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("buildsTable", this.eqFilters({
        applicationId: view.getProperty("/buildApp"),
        buildTarget: view.getProperty("/buildTarget"),
        buildStatus: view.getProperty("/buildStatus"),
        deployStatus: view.getProperty("/buildDeploy")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ buildApp: "", buildTarget: "", buildStatus: "", buildDeploy: "" }, this.onFilter);
    },

    onOpenBuildPage: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("build", { id: row.id });
    },

    onDownloadSelected: function () {
      var row = this.selectedObject("buildsTable");
      if (row && row.buildStatus === "succeeded") {
        this.downloadBundle(row);
      } else if (row) {
        this.toast("noBundle");
      }
    }
  });
});
