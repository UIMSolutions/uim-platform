sap.ui.define([
  "uim/abap/controller/BaseController",
  "uim/abap/model/models",
  "uim/abap/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * One compilation job: its diagnostics (in the UI language), the
   * intermediate code, the source of ad-hoc jobs and the figures of the
   * run. Run again (Compile), open the program, delete (Develop).
   */
  return BaseController.extend("uim.abap.controller.JobDetail", {
    onInit: function () {
      this.attachPage("job", "jobTitle", "diagnostics", function (tab, args) {
        if (this._id !== args.id) {
          this.getModel("view").setProperty("/job", null);
          this.getModel("view").setProperty("/diagnostics", []);
        }
        this._id = args.id;
        this.loadJob();
      }, "jobs");
    },

    /** The job through the REST API (the diagnostics come in the UI language). */
    loadJob: function () {
      var view = this.getModel("view");
      this.setBusy(true);
      return session.get(this.apiRoot() + "/jobs/" + encodeURIComponent(this._id), this.token()).then(function (job) {
        view.setProperty("/job", job);
        view.setProperty("/diagnostics", models.diagnostics(job.diagnostics));
        view.setProperty("/pageTitle", job.programName || this.text("adHocSource"));
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("job", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onRefreshJob: function () {
      this.loadJob();
    },

    onOpenProgram: function () {
      var job = this.getModel("view").getProperty("/job");
      if (job && job.programId) {
        this.getRouter().navTo("program", { id: job.programId });
      }
    },

    /** The same run again: the program (its current source) or the ad-hoc source. */
    onRerun: function () {
      var job = this.getModel("view").getProperty("/job");
      if (!job) {
        return;
      }
      var parameters = job.programId ? { programId: job.programId, checkOnly: !!job.checkOnly }
        : { sourceCode: job.sourceCode, programType: job.programType, checkOnly: !!job.checkOnly };
      this.invokeAction("Compile", parameters).then(function (next) {
        this.toast(next.status === "succeeded" ? "compileSucceeded" : "compileFailed",
          [next.programName || this.text("adHocSource"), next.errors, next.warnings]);
        this.getRouter().navTo("job", { id: next.id }, true);
      }.bind(this), this.showError.bind(this));
    },

    onDeleteJob: function () {
      this.confirm("confirmDeleteJob").then(function () {
        session.remove(this.serviceUrl(), models.entityPath("Jobs", this._id), this.token()).then(function () {
          this.toast("deleted");
          this.getRouter().navTo("jobs", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
