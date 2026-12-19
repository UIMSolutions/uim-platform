sap.ui.define([
  "uim/keystore/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The keystores of the tenant on the account, application and
   * subscription level: filters, upload, edit, delete (Manage), download
   * and the lookup (Lookup). A row opens the keystore with its entries and
   * the stored passwords that open it.
   */
  return BaseController.extend("uim.keystore.controller.Keystores", {
    onInit: function () {
      this.attachPage("keystores", "navKeystores", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("keystoresTable", this.eqFilters({
        format: view.getProperty("/ksFormat"),
        level: view.getProperty("/ksLevel"),
        status: view.getProperty("/ksStatus"),
        validity: view.getProperty("/ksValidity")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ ksFormat: "", ksLevel: "", ksStatus: "", ksValidity: "" }, this.onFilter);
    },

    onOpenKeystore: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("keystore", { id: row.id });
    }
  });
});
