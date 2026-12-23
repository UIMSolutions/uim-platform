sap.ui.define([
  "uim/privatelink/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The service instances of the tenant: filters (provider, state, plan),
   * full-text search, create, edit, suspend, resume and delete (Manage).
   * A row opens the instance with its endpoints and bindings.
   */
  return BaseController.extend("uim.privatelink.controller.Instances", {
    onInit: function () {
      this.attachPage("instances", "navInstances", "", function () {
        this.onFilter();
      });
    },

    /** The state "suspended" is a flag of the instance (its endpoint state is kept). */
    onFilter: function () {
      var view = this.getModel("view");
      var status = view.getProperty("/instStatus");
      var filters = this.eqFilters({
        iaasProvider: view.getProperty("/instProvider"),
        plan: view.getProperty("/instPlan"),
        status: status === "suspended" ? "" : status
      });
      if (status === "suspended") {
        filters = filters.concat(this.eqFilters({ suspended: true }));
      }
      this.applyFilters("instancesTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ instProvider: "", instStatus: "", instPlan: "" }, this.onFilter);
    },

    onOpenInstance: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("instance", { id: row.id });
    },

    onSuspendSelected: function () {
      var row = this.selectedObject("instancesTable");
      if (row) {
        this.openSuspend(row);
      }
    },

    onResumeSelected: function () {
      var row = this.selectedObject("instancesTable");
      if (row) {
        this.resumeInstance(row);
      }
    },

    /** Delete: refused by the backend while active bindings exist; the endpoints go with it. */
    onDeleteInstance: function () {
      var context = this.selected("instancesTable");
      if (!context) {
        return;
      }
      var row = context.getObject();
      this.confirm("confirmDeleteInstance", [row.name]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
