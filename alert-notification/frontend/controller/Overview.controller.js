sap.ui.define([
  "uim/alertnotification/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: KPIs of the tenant, the latest events, the deliveries that
   * need attention, sending an event, demo content and housekeeping.
   */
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
      var kpi = source.data("kpi");
      var target = source.data("target");
      var tab = source.data("tab");
      if (target === "events") {
        this.showEvents({ eventStatus: kpi === "unmatchedEvents" ? "unmatched" : "",
          eventSeverity: kpi === "criticalEventsLast24h" ? "critical" : "" });
        return;
      }
      if (target === "deliveries") {
        this.showDeliveries(tab, { deliveryStatus: kpi === "pendingDeliveries" ? "pending" : "" });
        return;
      }
      var view = this.getModel("view");
      if (target === "routing") {
        view.setProperty("/subscriptionState", kpi === "activeSubscriptions" ? "enabled" : "");
        view.setProperty("/actionState", kpi === "enabledActions" ? "enabled" : "");
        view.setProperty("/actionType", "");
        view.setProperty("/conditionProperty", "");
      }
      this.getRouter().navTo(target, { tab: tab });
    },

    /** An event: its deliveries. */
    onOpenEvent: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showDeliveries("all", { deliveryEvent: row.id }, row.subject);
    },

    /** A delivery that needs attention: the deliveries of its action. */
    onOpenDelivery: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showDeliveries("all", { deliveryAction: row.actionId }, row.actionName);
    },

    onAllEvents: function () {
      this.showEvents({});
    },

    onAllDeliveries: function () {
      this.showDeliveries("all");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.conditions, r.actions, r.subscriptions, r.events, r.deliveries]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.retriedDeliveries, r.recoveredDeliveries, r.failedDeliveries,
          r.fallbackDeliveries, r.endedSnoozes, r.expiredEvents, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
