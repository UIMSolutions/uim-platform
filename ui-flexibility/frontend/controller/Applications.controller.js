sap.ui.define([
  "uim/uiflexibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** The application registry (Manage maintains it). */
  return BaseController.extend("uim.uiflexibility.controller.Applications", {
    onInit: function () {
      this.attachPage("applications", "navApplications", "");
    },

    onStatusFilter: function (event) {
      this.applyFilters("applicationsTable", this.eqFilters({ status: event.getSource().getSelectedKey() }));
    },

    /** Deleting an application removes all of its content: confirm with the counts. */
    onDeleteApplication: function () {
      var context = this.selected("applicationsTable");
      if (!context) {
        return;
      }
      var a = context.getObject();
      this.confirm("confirmDeleteApplication", [a.name, a.changeCount, a.variantCount, a.personalizationCount]).then(function () {
        context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
