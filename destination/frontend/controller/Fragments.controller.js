sap.ui.define([
  "uim/destination/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Destination fragments: reusable sets of properties and credentials
   * that the find API merges into a destination (fragment values win).
   * Create, edit and delete need Manage; a fragment in use cannot be deleted.
   */
  return BaseController.extend("uim.destination.controller.Fragments", {
    onInit: function () {
      this.attachPage("fragments", "navFragments", "", function () {
        this.onFilter();
      });
    },

    /** A search hit or notification shows only its fragment. */
    onFilter: function () {
      this.applyFilters("fragmentsTable", this.eqFilters({ id: this.getModel("view").getProperty("/focusFragment") }));
    },

    onShowAll: function () {
      this.resetFilters({ focusFragment: "" }, this.onFilter);
    }
  });
});
