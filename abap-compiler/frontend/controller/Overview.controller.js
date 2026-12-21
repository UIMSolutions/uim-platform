sap.ui.define([
  "uim/abap/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the programs that do not compile (or were never
   * compiled), the latest compilation jobs and the actions of the service:
   * new program, compile source, demo content, housekeeping.
   */
  return BaseController.extend("uim.abap.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Compile" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "progState=failed;progType=" sets view model filters.
     */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      var filters = {};
      String(source.data("filter") || "").split(";").filter(Boolean).forEach(function (pair) {
        var i = pair.indexOf("=");
        filters[pair.substring(0, i)] = pair.substring(i + 1);
      });
      switch (target) {
      case "programs":
        this.showPrograms(filters);
        return;
      case "jobs":
        this.showJobs(filters);
        return;
      case "notifications":
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: source });
        return;
      default: {
        var parts = target.split(":");
        this.getRouter().navTo(parts[0], parts[1] ? { tab: parts[1] } : {});
      }
      }
    },

    onOpenProgram: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("program", { id: row.id });
    },

    onOpenJob: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("job", { id: row.id });
    },

    onAllPrograms: function () {
      this.showPrograms({});
    },

    onAllJobs: function () {
      this.showJobs({});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.programs, r.jobs]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.jobs, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
