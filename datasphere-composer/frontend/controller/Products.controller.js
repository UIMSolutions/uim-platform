sap.ui.define([
  "uim/datasphere/composer/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The data products of the tenant: filters (provider, status, enabled),
   * maintenance with the schema editor (Configure), record ingestion. A row
   * opens the data product with its source configuration and records.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Products", {
    onInit: function () {
      this.attachPage("products", "navProducts", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("productsTable", this.eqFilters({
        providerId: view.getProperty("/productProvider"),
        status: view.getProperty("/productStatus"),
        enabled: this.boolFilter(view.getProperty("/productEnabled"))
      }));
    },

    onClearFilter: function () {
      this.resetFilters(this.FILTERS.products, this.onFilter);
    },

    /** A new data product belongs to the provider of the filter. */
    dialogPrefill: function (key) {
      return key === "product" ? { providerId: this.getModel("view").getProperty("/productProvider") || "" } : {};
    },

    onOpenProduct: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("product", { id: row.id });
    },

    onIngestSelected: function () {
      var item = this.byId("productsTable").getSelectedItem();
      this.openIngestDialog(item ? item.getBindingContext().getObject().id : "");
    }
  });
});
