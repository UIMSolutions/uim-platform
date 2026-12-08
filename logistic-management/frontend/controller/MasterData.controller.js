sap.ui.define([
  "uim/logistics/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Master data (change: Configure): carriers with their transport modes and
   * contact (only active carriers take freight orders) and the locations —
   * warehouses, distribution centers, plants, hubs, ports, customers and
   * suppliers — that documents refer to.
   */
  return BaseController.extend("uim.logistics.controller.MasterData", {
    onInit: function () {
      this.attachPage("masterdata", "navMasterData", "carriers", function () {
        this.onCarrierFilter();
        this.onLocationFilter();
      });
    },

    onCarrierFilter: function () {
      this.applyFilters("carriersTable", this.eqFilters({ status: this.getModel("view").getProperty("/carrierStatus") }));
    },

    onClearCarrierFilters: function () {
      this.resetFilters({ carrierStatus: "" }, this.onCarrierFilter);
    },

    onLocationFilter: function () {
      this.applyFilters("locationsTable", this.eqFilters({
        locationType: this.getModel("view").getProperty("/locationType")
      }));
    },

    onClearLocationFilters: function () {
      this.resetFilters({ locationType: "" }, this.onLocationFilter);
    }
  });
});
