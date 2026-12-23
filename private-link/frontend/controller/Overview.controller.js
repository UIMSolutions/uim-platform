sap.ui.define([
  "uim/privatelink/controller/BaseController",
  "uim/privatelink/model/models",
  "uim/privatelink/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the endpoints waiting for approval, the
   * instances that need attention and the actions of the service: new
   * instance, endpoint, binding, demo content, housekeeping.
   */
  return BaseController.extend("uim.privatelink.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        this.loadStatistics();
        this.resumeTables(["pendingEndpoints", "attentionInstances"]);
      });
    },

    /** The Statistics singleton → KPI tiles and quotas in the view model (administrative KPIs for administrators). */
    loadStatistics: function () {
      var view = this.getModel("view");
      var isAdmin = this.getModel("session").getProperty("/isAdmin");
      return session.get(this.serviceUrl() + "Statistics", this.token()).then(function (stats) {
        var tiles = models.KPIS.concat(isAdmin ? models.ADMIN_KPIS : []).map(function (k) {
          var value = stats[k[0]];
          return { key: k[0], header: this.text("kpi_" + k[0]), icon: k[1], target: k[2],
            value: k[0] === "availabilityPercent" ? this.formatter.percentText(value) : this.formatter.count(value),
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

    /** "Your permissions: Read, Bind" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it; "instances?instStatus=failed" sets a view model filter. */
    onKpiPress: function (event) {
      var target = event.getSource().getBindingContext("view").getProperty("target");
      var parts = target.split("?");
      var filters = {};
      if (parts[1]) {
        var pair = parts[1].split("=");
        filters[pair[0]] = pair[1];
      }
      switch (parts[0]) {
      case "instances":
        this.showInstances(filters);
        return;
      case "endpoints":
        this.showEndpoints(filters);
        return;
      case "bindings":
        this.showBindings(filters);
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

    onOpenInstance: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("instance", { id: row.id });
    },

    onOpenEndpoint: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("instance", { id: row.serviceInstanceId, tab: "endpoints" });
    },

    onApproveRow: function (event) {
      this.openApprove(event.getSource().getBindingContext().getObject());
    },

    onRejectRow: function (event) {
      this.openReject(event.getSource().getBindingContext().getObject());
    },

    onAllInstances: function () {
      this.showInstances({});
    },

    onAllEndpoints: function () {
      this.showEndpoints({ epStatus: "pendingAcceptance" });
    },

    /** Refresh also the key figures after a dialog or an action. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadStatistics();
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.instances, r.endpoints, r.bindings]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.bindings, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
