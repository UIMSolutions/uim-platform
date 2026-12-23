sap.ui.define([
  "uim/dms/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Overview: key figures of the tenant (each leads to its filtered list),
   * the quotas of the plan, checked-out and recently changed documents
   * and the actions of the service: new document, demo content, housekeeping.
   */
  return BaseController.extend("uim.dms.controller.Overview", {
    onInit: function () {
      this.attachPage("overview", "navOverview", "", function () {
        var binding = this.byId("kpis").getElementBinding();
        if (binding) {
          binding.refresh();
        }
      });
    },

    /** "Your permissions: Read, Write" */
    scopesText: function (label, scopes) {
      return label + ": " + (Array.isArray(scopes) ? scopes.join(", ") : "");
    },

    /** A KPI tile leads to its list: target "documents?status=draft", "admin:users" or "notifications". */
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

    onOpenDocument: function (event) {
      this.getRouter().navTo("documents", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    },

    onAllDocuments: function () {
      this.showList("documents");
    },

    onSeed: function () {
      this.confirm("confirmSeed").then(function () {
        this.invokeAction("SeedDemoData", {}).then(function (r) {
          this.refreshAll();
          this.toast("seeded", [r.repositories, r.folders, r.documents, r.versions]);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onHousekeeping: function () {
      this.invokeAction("RunHousekeeping", {}).then(function (r) {
        this.refreshAll();
        this.toast("housekeepingDone", [r.checkedRepositories, r.failedRepositories, r.expiredDocuments, r.expiredPermissions, r.logEntries]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
