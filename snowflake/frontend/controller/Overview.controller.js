sap.ui.define([
  "uim/snowflake/controller/BaseController",
  "uim/snowflake/model/models",
  "uim/snowflake/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the data product shares that need attention
   * (errors, waiting, out of date), the open provisioning requests and the
   * actions of the service: new request, account, demo content, housekeeping.
   */
  return BaseController.extend("uim.snowflake.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        this.getModel("view").setProperty("/accountId", "");
        this.loadStatistics();
        this.resumeTables(["attentionShares", "openRequests"]);
      });
    },

    /** The Statistics singleton → KPI tiles and quotas in the view model (administrative KPIs for administrators). */
    loadStatistics: function () {
      var view = this.getModel("view");
      var isAdmin = this.getModel("session").getProperty("/isAdmin");
      return session.get(this.serviceUrl() + "Statistics", this.token()).then(function (stats) {
        var tiles = models.KPIS.concat(isAdmin ? models.ADMIN_KPIS : []).map(function (k) {
          return { key: k[0], header: this.text("kpi_" + k[0]), icon: k[1], target: k[2],
            value: this.formatter.count(stats[k[0]]), color: this.formatter.kpiColor(k[0], stats[k[0]]) };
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

    /** Refresh also the key figures after a dialog or an action. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadStatistics();
    },

    /** "Your permissions: Read, Operate" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the list behind it ("warehouses?status=started") or a tab ("admin:users"). */
    onKpiPress: function (event) {
      var target = event.getSource().getBindingContext("view").getProperty("target");
      var parts = target.split("?");
      if (models.RESOURCES[parts[0]]) {
        var filters = {};
        if (parts[1]) {
          var pair = parts[1].split("=");
          filters[pair[0]] = pair[1];
        }
        this.showList(parts[0], filters);
        return;
      }
      if (target === "notifications") {
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: event.getSource() });
        return;
      }
      var page = target.split(":");
      this.getRouter().navTo(page[0], page[1] ? { tab: page[1] } : {});
    },

    /** The complete entity of the row of a pressed button or list item. */
    rowOf: function (control, run) {
      this.requestRow(control.getBindingContext()).then(run.bind(this), this.showError.bind(this));
    },

    onOpenShare: function (event) {
      this.rowOf(event.getParameter("listItem"), function (row) {
        this.getRouter().navTo("account", { id: row.accountId, tab: "shares" });
      });
    },

    onSyncRow: function (event) {
      this.rowOf(event.getSource(), function (row) { this.operate("SyncShare", row); });
    },

    onOpenRequest: function () {
      this.showList("requests");
    },

    onCompleteRow: function (event) {
      this.rowOf(event.getSource(), function (row) { this.openOperation("complete", row); });
    },

    onAllShares: function () {
      this.showList("shares");
    },

    onAllRequests: function () {
      this.showList("requests");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.accounts, r.warehouses, r.databases, r.shares, r.requests]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.databases, r.requests, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
