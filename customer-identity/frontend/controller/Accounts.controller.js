sap.ui.define([
  "uim/customeridentity/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Service accounts (Configure): technical clients of the REST and OData
   * API. They get a token from /auth/token with their client id and
   * secret (client credentials). The secret is shown once, when the account
   * is created or its secret rotated; only a hint is kept.
   */
  return BaseController.extend("uim.customeridentity.controller.Accounts", {
    onInit: function () {
      this.attachPage("accounts", "navAccounts", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("accountsTable", this.eqFilters({ status: this.getModel("view").getProperty("/accStatus") }));
    },

    /** "Active", or "Expired" for an active account past its expiry (not usable). */
    accountText: function (status, usable) {
      return status === "active" && !this.formatter.bool(usable) ? this.text("notUsable")
        : this.formatter.enumText.call(this, status);
    },

    /** A new secret: the old one stops working at once. */
    onRotate: function () {
      var row = this.selectedObject("accountsTable");
      if (!row) {
        return;
      }
      this.confirm("confirmRotate", [row.name]).then(function () {
        this.invokeAction("RotateSecret", { id: row.id }).then(this.showSecret.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
