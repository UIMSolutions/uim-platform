sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the findings that need attention (critical, overdue or known exploited),
   * the riskiest applications, scanning of all applications, the advisory
   * catalog, demo content and housekeeping.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Remediate" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "findingSeverity=critical;findingSpecial=" sets view model filters.
     */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      var filters = {};
      String(source.data("filter") || "").split(";").filter(Boolean).forEach(function (pair) {
        var i = pair.indexOf("=");
        var value = pair.substring(i + 1);
        filters[pair.substring(0, i)] = value === "true" ? true : value;
      });
      switch (target) {
      case "findings":
        this.showFindings(filters);
        return;
      case "applications":
        this.showApplications(filters);
        return;
      case "advisories":
        this.getModel("view").setProperty("/advisoryExploited", !!filters.advisoryExploited);
        this.getRouter().navTo("advisories");
        return;
      case "exceptions":
        this.getModel("view").setProperty("/exceptionStatus", filters.exceptionStatus || "");
        this.getRouter().navTo("exceptions");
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

    onOpenFinding: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.applicationId, tab: "findings" });
    },

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.id });
    },

    onAllFindings: function () {
      this.showFindings({});
    },

    onAllApplications: function () {
      this.showApplications({});
    },

    onLoadCatalog: function () {
      this.invokeAction("LoadAdvisoryCatalog", {}).then(function (r) {
        this.toast("catalogLoaded", [r.advisories]);
      }.bind(this), this.showError.bind(this));
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.applications, r.components, r.advisories, r.scans, r.findings]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.expiredExceptions, r.reopenedFindings, r.scans, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
