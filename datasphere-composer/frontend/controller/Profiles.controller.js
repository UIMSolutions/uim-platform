sap.ui.define([
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/datasphere/composer/controller/BaseController"
], function (Filter, FilterOperator, BaseController) {
  "use strict";

  /**
   * The unified customer profiles of the latest successful run: search
   * (name, e-mail, city …), merged ones only. A row opens the profile with
   * its golden record and the source records it was composed from.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Profiles", {
    onInit: function () {
      this.attachPage("profiles", "navProfiles", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var merged = this.getModel("view").getProperty("/profileMerged");
      var filters = merged === "true" ? [new Filter("mergedRecords", FilterOperator.GT, 1)]
        : merged === "false" ? [new Filter("mergedRecords", FilterOperator.LE, 1)] : [];
      this.applyFilters("profilesTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters(this.FILTERS.profiles, this.onFilter);
    },

    onOpenProfile: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("profile", { id: row.id });
    }
  });
});
