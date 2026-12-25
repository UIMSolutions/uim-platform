sap.ui.define([
  "uim/agentry/controller/BaseController"
], function (BaseController) {
  "use strict";

  return BaseController.extend("uim.agentry.controller.Overview", {
    onInit: function () {
      this.getRouter().getTarget("overview").attachDisplay(this.onRefresh, this); // also for unknown addresses
    },

    /** Both bindings share one context, hence one request. */
    onRefresh: function () {
      var oBinding = this.byId("overviewPage").getElementBinding();
      if (oBinding && oBinding.getModel() === this.getModel()) {
        oBinding.refresh();
      } else {
        this.byId("overviewPage").bindElement("/Statistics");
      }
    },

    onTilePress: function (oEvent) {
      this.getRouter().navTo("resource", { resource: oEvent.getSource().data("target") });
    }
  });
});
