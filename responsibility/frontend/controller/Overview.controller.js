sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant, the latest job runs, demo content and housekeeping. */
  return BaseController.extend("uim.responsibility.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Develop" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it. */
    onKpiPress: function (event) {
      var source = event.getSource();
      if (source.data("tab") === "runs") {
        this.getModel("view").setProperty("/runState", source.data("state") || "");
      }
      this.getRouter().navTo(source.data("target"), source.data("tab") ? { tab: source.data("tab") } : {});
    },

    onOpenRuns: function () {
      this.getModel("view").setProperty("/runState", "");
      this.getRouter().navTo("workflows", { tab: "runs" });
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.workspaces, r.clusters, r.jobs, r.tables, r.models]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.timedOutRuns, r.terminatedClusters, r.stoppedWarehouses, r.runs, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
