sap.ui.define([
  "uim/healthfhir/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the latest abnormal results, the open
   * encounters and the actions of the service: new patient, demo data,
   * housekeeping.
   */
  return BaseController.extend("uim.healthfhir.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Write" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** Parse "obsAbnormal=true;rxStatus=active" into view model filters (true/false become booleans). */
    parseFilter: function (text) {
      var filters = {};
      String(text || "").split(";").filter(Boolean).forEach(function (pair) {
        var i = pair.indexOf("=");
        var value = pair.substring(i + 1);
        filters[pair.substring(0, i)] = value === "true" ? true : value === "false" ? false : value;
      });
      return filters;
    },

    /** A KPI tile leads to the page (and tab, "records:observations") that lists it, with its filter. */
    onKpiPress: function (event) {
      var source = event.getSource();
      var target = source.data("target");
      if (target === "notifications") {
        this.getOwnerComponent().getRootControl().getController().byId("shellBar")
          .fireNotificationsPressed({ button: source });
        return;
      }
      var parts = target.split(":");
      if (parts[0] === "admin") {
        this.getRouter().navTo("admin", { tab: parts[1] });
        return;
      }
      this.showWith(parts[0], parts[1], this.parseFilter(source.data("filter")));
    },

    /** A row of the attention lists opens the tab of its patient. */
    onOpenRecord: function (event) {
      var context = event.getParameter("listItem").getBindingContext();
      var tab = context.getPath().indexOf("/Observations") === 0 ? "observations" : "encounters";
      this.getRouter().navTo("patient", { id: context.getProperty("patientId"), tab: tab });
    },

    onAllObservations: function () {
      this.showWith("records", "observations", { obsAbnormal: true });
    },

    onAllEncounters: function () {
      this.showWith("records", "encounters", { encOpen: true });
    },

    /** New patient from the overview: opens the patient page after the create. */
    dialogPrefill: function () {
      return {};
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.patients, r.practitioners + r.organizations + r.medications, r.records]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
