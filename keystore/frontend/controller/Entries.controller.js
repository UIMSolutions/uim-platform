sap.ui.define([
  "uim/keystore/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * Every key entry of the tenant, soonest end of validity first: the
   * monitor of certificates and keys that expire. Filters by keystore,
   * type and validity; a row shows the certificate details.
   */
  return BaseController.extend("uim.keystore.controller.Entries", {
    onInit: function () {
      this.attachPage("entries", "navEntries", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("entriesTable", this.eqFilters({
        id: view.getProperty("/focusEntry"),
        keystoreId: view.getProperty("/entryKeystore"),
        entryType: view.getProperty("/entryType"),
        validity: view.getProperty("/entryValidity")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ focusEntry: "", entryKeystore: "", entryType: "", entryValidity: "" }, this.onFilter);
    },

    onShowAll: function () {
      this.resetFilters({ focusEntry: "" }, this.onFilter);
    },

    /** New entries go into the filtered keystore. */
    dialogPrefill: function (key) {
      return key === "entry" ? { keystoreId: this.getModel("view").getProperty("/entryKeystore") || "" } : {};
    },

    onEntryDetails: function (event) {
      var e = event.getParameter("listItem").getBindingContext().getObject();
      MessageBox.information(this.formatter.entryDetails.call(this, e), { title: e.alias, contentWidth: "38rem" });
    },

    onKeystoreLink: function (event) {
      var e = event.getSource().getBindingContext().getObject();
      this.getRouter().navTo("keystore", { id: e.keystoreId, tab: "entries" });
    },

    onOpenKeystore: function () {
      var e = this.selectedObject("entriesTable");
      if (e) {
        this.getModel("view").setProperty("/focusEntry", e.id);
        this.getRouter().navTo("keystore", { id: e.keystoreId, tab: "entries" });
      }
    }
  });
});
