sap.ui.define([
  "uim/responsibility/controller/BasePage"
], function (BasePage) {
  "use strict";

  /**
   * Workflows: jobs (Develop; run the own jobs, Operate runs all) and job
   * runs (cancel and repair the own runs; report states: Operate; delete:
   * Manage). The runs can be filtered by job and state.
   */
  return BasePage.extend("uim.responsibility.controller.Workflows", {
    tables: ["jobsTable", "runsTable"],

    onInit: function () {
      this.initPage("workflows", "navWorkflows", "jobs");
    },

    extraFilters: function (tableId) {
      if (tableId !== "runsTable") {
        return {};
      }
      var view = this.getModel("view");
      return { jobId: view.getProperty("/runJob"), state: view.getProperty("/runState") };
    },

    /** Row press or button: the runs of the job. */
    onShowRuns: function (event) {
      var item = event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("jobsTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/runJob", row.id);
        view.setProperty("/runState", "");
        this.getRouter().navTo("workflows", { tab: "runs" });
      }
    },

    onClearRunFilters: function () {
      var view = this.getModel("view");
      view.setProperty("/runJob", "");
      view.setProperty("/runState", "");
      this.onWorkspaceFilter();
    }
  });
});
