sap.ui.define([
  "uim/datasphere/composer/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The composition runs of the tenant (newest first): filter by result,
   * check the composition, start a run (Compose), delete old runs
   * (Configure). A row opens the run with its figures, findings and log.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Runs", {
    onInit: function () {
      this.attachPage("runs", "navRuns", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("runsTable", this.eqFilters({ status: this.getModel("view").getProperty("/runStatus") }));
    },

    onClearFilter: function () {
      this.resetFilters(this.FILTERS.runs, this.onFilter);
    },

    onCheck: function () {
      this.showCheck();
    },

    onOpenRunPage: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("run", { id: row.id });
    }
  });
});
