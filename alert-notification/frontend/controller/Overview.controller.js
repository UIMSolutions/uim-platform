sap.ui.define([
  "uim/alertnotification/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant, the instances by memory usage, demo content and housekeeping. */
  return BaseController.extend("uim.alertnotification.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Operate" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it, with the matching filter. */
    onKpiPress: function (event) {
      var source = event.getSource();
      var view = this.getModel("view");
      var instances = function (status) {
        return { instanceStatus: status, instancePlan: "", instanceHyperscaler: "" };
      };
      var filters = {
        activeInstances: instances("active"),
        pendingInstances: instances("provisioning"),
        stoppedInstances: instances("stopped"),
        failedInstances: instances("failed"),
        provisionedMemoryMb: instances(""),
        activeBindings: { bindingStatus: "active", bindingInstance: "" },
        expiringBindings: { bindingStatus: "active", bindingInstance: "" },
        completedBackups: { backupStatus: "completed", backupInstance: "" },
        failedBackups: { backupStatus: "failed", backupInstance: "" },
        availablePlans: { planStatus: "available" },
        cacheEntries: { keyType: "" },
        hitRatePercent: { keyType: "" }
      }[source.data("kpi")] || {};
      Object.keys(filters).forEach(function (path) { view.setProperty("/" + path, filters[path]); });
      this.getRouter().navTo(source.data("target"), { tab: source.data("tab") });
    },

    /** An instance: its keys. */
    onOpenInstance: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getModel("view").setProperty("/keyInstance", row.id);
      this.getRouter().navTo("data", { tab: "keys" });
    },

    onAllInstances: function () {
      var view = this.getModel("view");
      view.setProperty("/instanceStatus", "");
      view.setProperty("/instancePlan", "");
      view.setProperty("/instanceHyperscaler", "");
      this.getRouter().navTo("instances", { tab: "instances" });
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.plans, r.instances, r.bindings, r.accessRules, r.backups, r.cacheEntries]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.completedOperations, r.backupsTaken, r.expiredKeys, r.expiredBackups,
          r.removedInstances, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
