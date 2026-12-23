sap.ui.define([
  "uim/buildapps/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the applications without a good build, the
   * latest builds and the actions of the service: new application, build,
   * demo content, housekeeping.
   */
  return BaseController.extend("uim.buildapps.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Build" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "appState=failed;appType=" sets view model filters.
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
      case "applications":
        this.showApplications(filters);
        return;
      case "builds":
        this.showBuilds(filters);
        return;
      case "components":
        this.showWith("components", { compCategory: "", compStatus: "" });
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

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.id });
    },

    onOpenBuildPage: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("build", { id: row.id });
    },

    onAllApplications: function () {
      this.showApplications({});
    },

    onAllBuilds: function () {
      this.showBuilds({});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.applications, r.components, r.builds]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.builds, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
