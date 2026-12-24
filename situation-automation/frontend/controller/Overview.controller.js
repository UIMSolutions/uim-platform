sap.ui.define([
  "uim/situationautomation/controller/BaseController",
  "uim/situationautomation/model/models",
  "uim/situationautomation/model/session"
], function (BaseController, models, session) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the situations that need attention (escalated,
   * overdue, critical), the open ones and the actions of the service: new
   * situation, template, rule, demo content, housekeeping.
   */
  return BaseController.extend("uim.situationautomation.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        this.loadStatistics();
        this.resumeTables(["attentionSituations", "openSituations"]);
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
            value: k[0] === "automationPercent" ? this.formatter.percentText(value)
              : k[0] === "avgResolutionHours" ? this.formatter.hours(value) : this.formatter.count(value),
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

    /** "Your permissions: Read, Process" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it; "situations?sitStatus=open" sets a view model filter. */
    onKpiPress: function (event) {
      var target = event.getSource().getBindingContext("view").getProperty("target");
      var parts = target.split("?");
      var filters = {};
      if (parts[1]) {
        var pair = parts[1].split("=");
        filters[pair[0]] = pair[1];
      }
      switch (parts[0]) {
      case "situations":
        this.showSituations(filters);
        return;
      case "templates":
        this.showTemplates(filters);
        return;
      case "rules":
        this.showRules(filters);
        return;
      case "actions":
        this.showActions(filters);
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

    /** A situation opens the situations tab of its template. */
    onOpenSituation: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("template", { id: row.situationTemplateId, tab: "situations" });
    },

    onResolveRow: function (event) {
      this.openResolve(event.getSource().getBindingContext().getObject());
    },

    onAssignRow: function (event) {
      this.openAssign(event.getSource().getBindingContext().getObject());
    },

    onAllSituations: function () {
      this.showSituations({});
    },

    onAllTemplates: function () {
      this.showTemplates({});
    },

    /** Refresh also the key figures after a dialog or an action. */
    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.loadStatistics();
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.templates, r.situations, r.actions, r.rules]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.escalated, r.situations, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
