sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the latest failed messages and the actions of
   * the service: publish an event, demo content and housekeeping.
   */
  return BaseController.extend("uim.integrationsuite.controller.Overview", {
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

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "msgStatus=failed;msgFlow=" sets view model filters.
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
      case "monitor":
        this.showMessages(filters);
        return;
      case "design:flows":
        this.showFlows(filters, true);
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

    /** A failed message opens the monitor of its flow. */
    onOpenFailure: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showMessages({ msgStatus: "failed", msgFlow: row.flowId });
    },

    onAllMessages: function () {
      this.showMessages({});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.packages, r.flows, r.messages, r.apiProxies, r.queues]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries, r.purgedMessages, r.expiredEvents]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
