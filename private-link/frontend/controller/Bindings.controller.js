sap.ui.define([
  "uim/privatelink/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The bindings of applications to service instances: filters (state,
   * instance), full-text search, bind, credentials, revoke and delete
   * (Bind). A binding takes the address of the ready endpoint of its
   * instance; a row opens the instance.
   */
  return BaseController.extend("uim.privatelink.controller.Bindings", {
    onInit: function () {
      this.attachPage("bindings", "navBindings", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("bindingsTable", this.eqFilters({
        status: view.getProperty("/bindStatus"),
        serviceInstanceId: view.getProperty("/bindInstance")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ bindStatus: "", bindInstance: "" }, this.onFilter);
    },

    onOpenBinding: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("instance", { id: row.serviceInstanceId, tab: "bindings" });
    }
  });
});
