sap.ui.define([
  "uim/privatelink/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The private endpoints of all instances: filters (state, instance),
   * full-text search and the approval workflow (Manage): approve with the
   * private address, reject, change the state (ready, disconnected,
   * failed …). A row opens its instance.
   */
  return BaseController.extend("uim.privatelink.controller.Endpoints", {
    onInit: function () {
      this.attachPage("endpoints", "navEndpoints", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("endpointsTable", this.eqFilters({
        status: view.getProperty("/epStatus"),
        serviceInstanceId: view.getProperty("/epInstance")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ epStatus: "", epInstance: "" }, this.onFilter);
    },

    onOpenEndpoint: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("instance", { id: row.serviceInstanceId, tab: "endpoints" });
    }
  });
});
