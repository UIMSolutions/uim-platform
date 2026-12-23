sap.ui.define([
  "uim/buildapps/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The palette of UI components the pages of all applications use:
   * filters (category, status), search, create, edit and delete (Design).
   * A component in use cannot be deleted.
   */
  return BaseController.extend("uim.buildapps.controller.Components", {
    onInit: function () {
      this.attachPage("components", "navComponents", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("componentsTable", this.eqFilters({
        category: view.getProperty("/compCategory"),
        status: view.getProperty("/compStatus")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ compCategory: "", compStatus: "" }, this.onFilter);
    }
  });
});
