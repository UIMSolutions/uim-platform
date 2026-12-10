sap.ui.define([
  "uim/destination/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the destinations whose check failed or that are
   * inactive, the certificates that expire, and the actions of the
   * service: create, lookup, import / export, demo content, housekeeping.
   */
  return BaseController.extend("uim.destination.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var context = this.byId("kpis").getElementBinding();
        if (context) {
          context.refresh();
        }
      });
    },

    /** "Your permissions: Read, Lookup" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /**
     * A KPI tile leads to the page (and tab) that lists it; the filter
     * "dstStatus=active;dstCheck=" sets view model filters.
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
      case "destinations":
        this.showDestinations(filters);
        return;
      case "certificates":
        this.showCertificates(filters);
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

    onOpenDestination: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("destination", { id: row.id });
    },

    onOpenCertificate: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.openTarget("certificate", row.id);
    },

    onAllDestinations: function () {
      this.showDestinations({});
    },

    onAllCertificates: function () {
      this.showCertificates({});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.destinations, r.certificates, r.fragments]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries, r.checkedDestinations, r.expiringCertificates,
          r.expiredCertificates]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
