sap.ui.define([
  "uim/healthfhir/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** The patients of the tenant: search, filters, new patient; a row opens the patient page. */
  return BaseController.extend("uim.healthfhir.controller.Patients", {
    onInit: function () {
      this.attachPage("patients", "navPatients", "", function () {
        this.filterTable("patientsTable");
      });
    },

    onOpenPatientRow: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("patient", { id: row.id });
    }
  });
});
