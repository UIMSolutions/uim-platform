sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "uim/solutionlifecycle/model/models",
  "uim/solutionlifecycle/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the running and failed operations, the solutions
   * with an available update and the actions of the service: upload an
   * archive, deploy, demo content, housekeeping.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        this.loadStatistics();
        this.resumeTables(["recentOperations", "updateSolutions"]);
      });
      this.followOperations("overview");
    },

    /** The Statistics singleton → KPI tiles and quotas in the view model (administrative KPIs for administrators). */
    loadStatistics: function () {
      var view = this.getModel("view");
      var isAdmin = this.getModel("session").getProperty("/isAdmin");
      return session.get(this.serviceUrl() + "Statistics", this.token()).then(function (stats) {
        var tiles = models.KPIS.concat(isAdmin ? models.ADMIN_KPIS : []).map(function (k) {
          var value = stats[k[0]];
          return { key: k[0], header: this.text("kpi_" + k[0]), icon: k[1], target: k[2],
            value: k[0] === "successPercent" ? this.formatter.percentText(value)
              : k[0] === "avgDurationSeconds" ? this.formatter.duration(value) : this.formatter.count(value),
            color: this.formatter.kpiColor(k[0], value) };
        }.bind(this));
        view.setProperty("/stats", stats);
        view.setProperty("/kpis", tiles);
      }.bind(this), function (error) {
        view.setProperty("/kpis", []);
        if (error.status === 401) {
          this.showError(error);
        }
      }.bind(this));
    },

    onRefresh: function () {
      this.loadStatistics();
      this.refreshAll();
    },

    /** "Your permissions: Read, Deploy" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it; "solutions?solStatus=failed" sets a view model filter. */
    onKpiPress: function (event) {
      var target = event.getSource().getBindingContext("view").getProperty("target");
      var parts = target.split("?");
      var filters = {};
      if (parts[1]) {
        var pair = parts[1].split("=");
        filters[pair[0]] = pair[1];
      }
      switch (parts[0]) {
      case "solutions":
        this.showSolutions(filters);
        return;
      case "operations":
        this.showOperations(filters);
        return;
      case "subscriptions":
        this.showSubscriptions(filters);
        return;
      case "notifications":
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: event.getSource() });
        return;
      default: {
        var page = parts[0].split(":");
        this.getRouter().navTo(page[0], page[1] ? { tab: page[1] } : {});
      }
      }
    },

    onUpdateRow: function (event) {
      this.openUpdate(event.getSource().getBindingContext().getObject());
    },

    onAllSolutions: function () {
      this.showSolutions({});
    },

    onAllOperations: function () {
      this.showOperations({});
    },

    /** Refresh also the key figures after a dialog or an action. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadStatistics();
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.archives, r.solutions, r.operations]);
          this.publish("started");
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.operations, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
