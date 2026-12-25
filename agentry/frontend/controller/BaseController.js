sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/m/MessageBox",
  "uim/agentry/model/formatter",
  "uim/agentry/model/api",
  "uim/agentry/model/forms"
], function (Controller, MessageBox, formatter, api, forms) {
  "use strict";

  return Controller.extend("uim.agentry.controller.BaseController", {
    formatter: formatter,

    getRouter: function () {
      return this.getOwnerComponent().getRouter();
    },

    getModel: function (sName) {
      return this.getOwnerComponent().getModel(sName);
    },

    getSession: function () {
      return this.getModel("session").getData();
    },

    /** bOptional: undefined instead of the key if there is no such text. */
    getText: function (sKey, aArgs, bOptional) {
      return this.getOwnerComponent().getText(sKey, aArgs, bOptional);
    },

    /** Enumeration value → text in the user's language. */
    enumText: function (sValue) {
      return (sValue && this.getText("enum_" + sValue, null, true)) || formatter.enumText(sValue);
    },

    /** Known error codes in the user's language, else the message of the service. */
    errorText: function (oError) {
      var iMin = this.getSession().minPasswordLength;
      return (oError && oError.code && this.getText("error_" + oError.code, [iMin], true))
        || (oError && oError.message) || this.getText("error_unknown");
    },

    showError: function (oError) {
      if (!(oError && oError.handled)) { // an ended session has its own dialog
        MessageBox.error(this.errorText(oError));
      }
    },

    /** See model/forms.js; adds the texts and the value helps. */
    openForm: function (mOptions) {
      var that = this;
      return forms.open(Object.assign({
        text: this.getText.bind(this),
        enumText: this.enumText.bind(this),
        errorText: this.errorText.bind(this),
        load: function (f) {
          return api.list(f.set, "$select=id," + f.text + "&$orderby=" + f.text + "&$top=1000"
            + (f.filter ? "&$filter=" + encodeURIComponent(f.filter) : ""));
        },
        onOpen: function (oDialog) {
          that.getView().addDependent(oDialog);
        }
      }, mOptions));
    }
  });
});
