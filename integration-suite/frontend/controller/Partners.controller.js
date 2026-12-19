sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * B2B trading partners (Develop): customers, suppliers, logistics
   * providers, banks and subsidiaries with their message standard
   * (EDIFACT, X12, IDoc …), identifier (GLN, DUNS …) and agreements.
   */
  return BaseController.extend("uim.integrationsuite.controller.Partners", {
    onInit: function () {
      this.attachPage("partners", "navPartners", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("partnersTable", this.eqFilters({ partnerType: this.getModel("view").getProperty("/prtType") }));
    }
  });
});
