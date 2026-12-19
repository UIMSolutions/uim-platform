sap.ui.define([
  "uim/keystore/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, the key entries that expire or have expired,
   * disabled and empty keystores, and the actions of the service: upload,
   * lookup, read a password, demo content, housekeeping.
   */
  return BaseController.extend("uim.keystore.controller.Overview", {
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
     * "ksStatus=active;ksLevel=" sets view model filters.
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
      case "keystores":
        this.showKeystores(filters);
        return;
      case "entries":
        this.showEntries(filters);
        return;
      case "passwords":
        this.showPasswords(filters);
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

    onOpenEntry: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.openTarget("entry", row.id, row.keystoreId);
    },

    onOpenKeystore: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("keystore", { id: row.id });
    },

    onAllEntries: function () {
      this.showEntries({});
    },

    onAllKeystores: function () {
      this.showKeystores({});
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.toast("seeded", [r.keystores, r.entries, r.passwords]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.toast("housekeepingDone", [r.logEntries, r.expiringEntries, r.expiredEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
