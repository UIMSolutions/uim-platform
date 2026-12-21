sap.ui.define([
  "uim/abap/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The compilation jobs of the tenant (newest first): filters (status,
   * program), the ad-hoc compiler (Compile) and delete (Develop). A row
   * opens the job with its diagnostics and the intermediate code.
   */
  return BaseController.extend("uim.abap.controller.Jobs", {
    onInit: function () {
      this.attachPage("jobs", "navJobs", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("jobsTable", this.eqFilters({
        status: view.getProperty("/jobStatus"),
        programId: view.getProperty("/jobProgram")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ jobStatus: "", jobProgram: "" }, this.onFilter);
    },

    onOpenJob: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("job", { id: row.id });
    }
  });
});
