sap.ui.define([
  "uim/featureflags/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: KPIs of the tenant, the flags that need attention (expired),
   * the recently changed flags, demo content and housekeeping.
   */
  return BaseController.extend("uim.featureflags.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Toggle" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to the page (and tab) that lists it, with the matching filter. */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      var filter = source.data("filter");
      if (target === "flags") {
        var states = ["enabled", "disabled", "archived"];
        this.showFlags(states.indexOf(filter) >= 0 ? { flagState: filter } : { flagSpecial: filter });
        return;
      }
      if (target === "notifications") {
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: source });
        return;
      }
      var parts = target.split(":");
      this.getRouter().navTo(parts[0], parts[1] ? { tab: parts[1] } : {});
    },

    onOpenFlag: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("flag", { id: row.id });
    },

    onAllFlags: function () {
      this.showFlags({});
    },

    onEvaluate: function () {
      this.getRouter().navTo("evaluate");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.instances, r.flags, r.rules, r.evaluations]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.flushedEvaluations, r.flushedFlags, r.expiredFlags, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
