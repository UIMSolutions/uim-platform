sap.ui.define([
  "uim/healthfhir/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The clinical records of all patients of the tenant (encounters,
   * conditions, observations, prescriptions) with filters. New records are
   * created on the page of their patient; the patient link leads there.
   */
  return BaseController.extend("uim.healthfhir.controller.Records", {
    onInit: function () {
      this.attachPage("records", "navRecords", "encounters", function (tab) {
        this.filterTable(tab + "Table");
      });
    }
  });
});
