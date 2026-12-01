sap.ui.define([
  "uim/print/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant, the latest print tasks, quick printing. */
  return BaseController.extend("uim.print.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your scopes: Read, Print" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page that lists it. */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      var kpi = source.data("kpi");
      if (target === "admin") {
        this.getRouter().navTo("admin", { tab: kpi === "warningsLast24h" ? "logs" : "users" });
      } else if (target === "devices") {
        this.getRouter().navTo("devices", { tab: kpi === "activeClients" ? "clients" : "printers" });
      } else if (target === "tasks") {
        var status = { pendingTasks: "pending", printedLast24h: "printed", failedTasks: "failed" }[kpi] || "";
        this.getModel("view").setProperty("/taskStatus", status);
        this.getRouter().navTo("tasks");
      } else {
        this.getRouter().navTo(target);
      }
    },

    onOpenTasks: function () {
      this.getRouter().navTo("tasks");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.queues, r.printers, r.documents, r.tasks]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
