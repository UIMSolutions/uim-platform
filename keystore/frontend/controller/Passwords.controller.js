sap.ui.define([
  "uim/keystore/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The Password Storage: secrets applications read by alias (per account
   * and application), optionally linked to the keystore they open. Values
   * are write-only; showing one (Lookup) is counted and audited.
   */
  return BaseController.extend("uim.keystore.controller.Passwords", {
    onInit: function () {
      this.attachPage("passwords", "navPasswords", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("passwordsTable", this.eqFilters({
        id: view.getProperty("/focusPassword"),
        keystoreId: view.getProperty("/pwKeystore")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ focusPassword: "", pwKeystore: "" }, this.onFilter);
    },

    onShowAll: function () {
      this.resetFilters({ focusPassword: "" }, this.onFilter);
    },

    dialogPrefill: function (key) {
      if (key === "keyPassword") {
        return { keystoreId: this.getModel("view").getProperty("/pwKeystore") || "" };
      }
      if (key === "readPassword") {
        this.getModel("view").setProperty("/revealed", null);
      }
      return {};
    },

    onKeystoreLink: function (event) {
      var p = event.getSource().getBindingContext().getObject();
      if (p.keystoreId) {
        this.getRouter().navTo("keystore", { id: p.keystoreId, tab: "passwords" });
      }
    }
  });
});
