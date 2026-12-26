sap.ui.define([
  "uim/servicemanager/controller/BaseController",
  "uim/servicemanager/model/models",
  "uim/servicemanager/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its list), the
   * quotas of the plan, the instances that need attention, the running
   * operations and the main actions.
   */
  return BaseController.extend("uim.servicemanager.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        this.loadStatistics();
        this.resumeTables(["attentionInstances", "openOperations"]);
      });
    },

    /** The Statistics singleton → KPI tiles and quotas in the view model. */
    loadStatistics: function () {
      var view = this.getModel("view");
      return session.get(this.serviceUrl() + "Statistics", this.token()).then(function (stats) {
        view.setProperty("/stats", stats);
        view.setProperty("/kpis", models.KPIS.map(function (k) {
          return { key: k[0], header: this.text("kpi_" + k[0]), icon: k[1], target: k[2],
            value: this.formatter.count(stats[k[0]]), color: this.formatter.kpiColor(k[0], stats[k[0]]) };
        }.bind(this)));
      }.bind(this), function (error) {
        view.setProperty("/kpis", []);
        if (error.status === 401) {
          this.showError(error);
        }
      }.bind(this));
    },

    onRefresh: function () {
      this.refreshAll();
    },

    /** Refresh also the key figures after a dialog or an action. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadStatistics();
    },

    /** "Your permissions: Read, Write" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A tile leads to its list: "instances?instances=failed" sets the status filter. */
    onKpiPress: function (event) {
      var parts = event.getSource().getBindingContext("view").getProperty("target").split("?");
      this.showList(parts[0], parts[1] ? parts[1].split("=")[1] : "");
    },

    onOpenInstance: function (event) {
      this.getRouter().navTo("instance", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    },

    onAllInstances: function () {
      this.showList("instances");
    },

    onAllOperations: function () {
      this.showList("operations");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        return this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.offerings, r.instances, r.bindings]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
