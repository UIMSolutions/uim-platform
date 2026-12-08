sap.ui.define([
  "uim/featureflags/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Service instances (environments such as dev, prod): each has its own flags. */
  return BaseController.extend("uim.featureflags.controller.Instances", {
    onInit: function () {
      this.attachPage("instances", "navInstances", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("instancesTable", this.eqFilters({
        environment: this.getModel("view").getProperty("/instanceEnvironment")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ instanceEnvironment: "" }, this.onFilter);
    },

    /** An instance: its flags. */
    onOpenInstance: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showFlags({ flagInstance: row.id });
    },

    /** Deleting an instance deletes its flags and rules as well. */
    onDeleteInstance: function () {
      var context = this.selected("instancesTable");
      if (!context) {
        return;
      }
      var row = context.getObject();
      this.confirm("confirmDeleteInstance", [row.name, row.flagCount || 0]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
