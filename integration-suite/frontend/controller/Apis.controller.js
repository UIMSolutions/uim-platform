sap.ui.define([
  "uim/integrationsuite/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * API management (Develop): API proxies (base path, target endpoint,
   * policies; lifecycle draft → published → deprecated → retired) and API
   * products that bundle published proxies with a quota for consumers.
   */
  return BaseController.extend("uim.integrationsuite.controller.Apis", {
    onInit: function () {
      this.attachPage("apis", "navApis", "proxies", function () {
        this.resumeTables(["productsTable"]);
        this.onProxyFilter();
      });
    },

    onProxyFilter: function () {
      this.applyFilters("proxiesTable", this.eqFilters({ status: this.getModel("view").getProperty("/apiStatus") }));
    },

    /** Lifecycle of the selected proxy (the backend refuses transitions back to draft and out of retired). */
    onProxyStatus: function (event) {
      var status = event.getParameter("item").getKey();
      var row = this.selectedObject("proxiesTable");
      if (row) {
        this.setStatus("ApiProxies", row, status);
      }
    },

    onProductPublish: function () {
      var row = this.selectedObject("productsTable");
      if (row) {
        this.setStatus("ApiProducts", row, "published");
      }
    },

    setStatus: function (set, row, status) {
      this.setBusy(true);
      this.patchEntity(set, row.id, { status: status }).then(function () {
        this.toast("statusChanged", [row.name, this.formatter.enumText.call(this, status)]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    }
  });
});
