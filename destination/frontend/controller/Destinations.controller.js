sap.ui.define([
  "uim/destination/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The destinations of the tenant (subaccount and service instance level):
   * filters, create, edit, delete, connection check (Manage), the find API
   * (Lookup) and import / export in the SAP BTP format. A row opens the
   * destination with its configuration, properties and lookup preview.
   */
  return BaseController.extend("uim.destination.controller.Destinations", {
    onInit: function () {
      this.attachPage("destinations", "navDestinations", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("destinationsTable", this.eqFilters({
        destinationType: view.getProperty("/dstType"),
        proxyType: view.getProperty("/dstProxy"),
        authentication: view.getProperty("/dstAuth"),
        level: view.getProperty("/dstLevel"),
        status: view.getProperty("/dstStatus"),
        checkStatus: view.getProperty("/dstCheck")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ dstType: "", dstProxy: "", dstAuth: "", dstLevel: "", dstStatus: "", dstCheck: "" },
        this.onFilter);
    },

    onOpenDestination: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("destination", { id: row.id });
    },

    /** The find API for the selected destination (its service instance, if it is one of an instance). */
    onLookupSelected: function () {
      var row = this.selectedObject("destinationsTable");
      if (row) {
        this.openLookup({ name: row.name, serviceInstance: row.level === "serviceInstance" ? row.serviceInstance : "" });
      }
    }
  });
});
