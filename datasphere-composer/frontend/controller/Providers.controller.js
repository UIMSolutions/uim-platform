sap.ui.define([
  "uim/datasphere/composer/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The data providers of the tenant (source systems such as SAP S/4HANA
   * Cloud or a web shop): filters, maintenance (Configure). A provider
   * with data products cannot be deleted. A row opens its data products.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Providers", {
    onInit: function () {
      this.attachPage("providers", "navProviders", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("providersTable", this.eqFilters({
        systemType: view.getProperty("/providerType"),
        status: view.getProperty("/providerStatus")
      }));
    },

    onClearFilter: function () {
      this.resetFilters(this.FILTERS.providers, this.onFilter);
    },

    onShowProducts: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showList("products", { productProvider: row.id });
    }
  });
});
