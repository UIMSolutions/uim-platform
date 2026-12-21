sap.ui.define([
  "uim/eventmesh/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the fullest queues, the latest messages and the
   * actions of the service: publish, demo content, housekeeping.
   */
  return BaseController.extend("uim.eventmesh.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var binding = this.byId("kpis").getElementBinding();
        if (binding) {
          binding.refresh();
        }
      });
    },

    /** "Your permissions: Read, Publish" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to its list: target "messages?status=pending", "admin:users" or "notifications". */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      if (target === "notifications") {
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: source });
        return;
      }
      var admin = target.split(":");
      if (admin[1]) {
        this.getRouter().navTo(admin[0], { tab: admin[1] });
        return;
      }
      var parts = target.split("?");
      var filters = {};
      if (parts[1]) {
        filters[parts[1].split("=")[0]] = parts[1].split("=")[1];
      }
      this.showList(parts[0], filters);
    },

    onOpenQueue: function (event) {
      this.getRouter().navTo("queue", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    },

    onOpenMessage: function (event) {
      this.openDetails("EventMessages", event.getParameter("listItem").getBindingContext().getProperty("id"));
    },

    onAllQueues: function () {
      this.showList("queues");
    },

    onAllMessages: function () {
      this.showList("messages");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.brokers, r.queues, r.messages]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.expired, r.redelivered + r.deadLettered, r.messages]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
