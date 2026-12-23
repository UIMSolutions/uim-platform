sap.ui.define([
  "uim/datasphere/composer/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the composition check, the latest runs and the
   * actions of the service: start a run, check, demo data, housekeeping.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Compose" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "runStatus=failed;…" sets view model filters.
     */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      var filters = {};
      String(source.data("filter") || "").split(";").filter(Boolean).forEach(function (pair) {
        var i = pair.indexOf("=");
        filters[pair.substring(0, i)] = pair.substring(i + 1);
      });
      if (this.FILTERS[target]) {
        this.showList(target, filters);
        return;
      }
      switch (target) {
      case "check":
        this.onCheck();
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

    /** Check the composition of all enabled data products and show the findings. */
    onCheck: function () {
      this.checkComposition().then(function (check) {
        if (check) {
          this.byId("checkPanel").setExpanded(true);
        }
      }.bind(this));
    },

    onOpenRunPage: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("run", { id: row.id });
    },

    onAllRuns: function () {
      this.showList("runs", {});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.providers, r.dataProducts, r.rules, r.records, r.profiles]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.runs, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
