sap.ui.define([
  "uim/uiflexibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Overview: KPIs of the tenant and the applications. */
  return BaseController.extend("uim.uiflexibility.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your scopes: Read, Personalize" */
    rolesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page that lists it. */
    onKpiPress: function (event) {
      var kpi = event.getSource().data("kpi");
      if (["users", "lockedUsers", "warningsLast24h"].indexOf(kpi) >= 0) {
        this.getRouter().navTo("admin", { tab: kpi === "warningsLast24h" ? "logs" : "users" });
      } else if (["personalizations", "personalizedUsers", "userChanges"].indexOf(kpi) >= 0) {
        this.getRouter().navTo("personalization", {});
      } else {
        this.getRouter().navTo("applications");
      }
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.applications, r.changes, r.variants, r.versions]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
