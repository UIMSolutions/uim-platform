sap.ui.define([
  "uim/healthfhir/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Practitioners, organizations and medications (maintained with the Manage permission). */
  return BaseController.extend("uim.healthfhir.controller.MasterData", {
    onInit: function () {
      this.attachPage("masterdata", "navMasterData", "practitioners", function (tab) {
        this.filterTable(tab + "Table");
      });
    }
  });
});
