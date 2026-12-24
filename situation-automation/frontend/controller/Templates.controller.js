sap.ui.define([
  "uim/situationautomation/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The situation templates of the tenant: filters (category, severity,
   * state), full-text search, create, edit, activate, deactivate and delete
   * (Manage). A new template is a draft: situations can be raised once it
   * is active. A row opens the template with its situations and rules.
   */
  return BaseController.extend("uim.situationautomation.controller.Templates", {
    onInit: function () {
      this.attachPage("templates", "navTemplates", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("templatesTable", this.eqFilters({
        category: view.getProperty("/tplCategory"),
        severity: view.getProperty("/tplSeverity"),
        status: view.getProperty("/tplStatus")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ tplCategory: "", tplSeverity: "", tplStatus: "" }, this.onFilter);
    },

    onOpenTemplate: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("template", { id: row.id });
    },

    /** Delete: refused by the backend while open situations exist; its rules and closed situations go with it. */
    onDeleteTemplate: function () {
      var context = this.selected("templatesTable");
      if (!context) {
        return;
      }
      this.confirm("confirmDeleteTemplate", [context.getObject().name]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
