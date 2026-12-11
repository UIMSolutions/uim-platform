sap.ui.define([
  "uim/customeridentity/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the executions that wait for an approval, run
   * or failed, and the actions of the service: run a command, publish an
   * event, the built-in catalog, demo content and housekeeping.
   */
  return BaseController.extend("uim.customeridentity.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Execute" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "exeStatus=failed;exeTrigger=" sets view model filters.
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
      case "commands":
        this.showCommands(filters);
        return;
      case "executions":
        this.showExecutions(filters);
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

    onOpenExecution: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("execution", { id: row.id });
    },

    onAllExecutions: function () {
      this.showExecutions({});
    },

    onAllCommands: function () {
      this.showCommands({});
    },

    onLoadBuiltIn: function () {
      this.invokeAction("LoadBuiltInCatalog", {}).then(function (r) {
        this.toast("builtInLoaded", [r.commands]);
      }.bind(this), this.showError.bind(this));
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.commands, r.executions, r.schedules, r.triggers]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries, r.timedOutExecutions, r.scheduledRuns, r.purgedExecutions]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
