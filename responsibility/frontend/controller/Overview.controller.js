sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant, the latest determinations, demo content and housekeeping. */
  return BaseController.extend("uim.responsibility.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Determine" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it. */
    onKpiPress: function (event) {
      var source = event.getSource();
      if (source.data("target") === "determination") {
        this.getModel("view").setProperty("/logStatus", source.data("status") || "");
      }
      this.getRouter().navTo(source.data("target"), source.data("tab") ? { tab: source.data("tab") } : {});
    },

    onOpenLog: function () {
      this.getModel("view").setProperty("/logStatus", "");
      this.getRouter().navTo("determination", { tab: "log" });
    },

    onOpenDetermination: function () {
      this.getRouter().navTo("determination", { tab: "determine" });
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.teams, r.members, r.contexts, r.rules, r.definitions, r.determinations]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.expiredDefinitions, r.expiredMembers, r.determinationLogs, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
