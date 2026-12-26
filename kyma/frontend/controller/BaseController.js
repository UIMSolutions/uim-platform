sap.ui.define([
  "sap/ui/core/mvc/Controller",
  "sap/ui/core/Fragment",
  "sap/ui/core/UIComponent",
  "sap/m/MessageBox",
  "uim/kyma/model/catalog",
  "uim/kyma/model/formatter",
  "uim/kyma/model/preferences"
], function (Controller, Fragment, UIComponent, MessageBox, catalog, formatter, preferences) {
  "use strict";

  return Controller.extend("uim.kyma.controller.BaseController", {
    formatter: formatter,

    getRouter: function () {
      return UIComponent.getRouterFor(this);
    },

    getModel: function (sName) {
      return this.getView().getModel(sName) || this.getOwnerComponent().getModel(sName);
    },

    getText: function (sKey, aArgs) {
      return this.getOwnerComponent().getModel("i18n").getResourceBundle().getText(sKey, aArgs);
    },

    /** Translated text, or the fallback if the key is unknown. */
    getTextOr: function (sKey, sFallback) {
      var oBundle = this.getOwnerComponent().getModel("i18n").getResourceBundle();
      return oBundle.hasText(sKey) ? oBundle.getText(sKey) : sFallback;
    },

    /** Known error codes are translated, everything else shows the message of the backend. */
    errorText: function (oError) {
      var sMessage = (oError && (oError.message || oError.statusText)) || String(oError);
      var sCode = oError && (oError.code || (oError.error && oError.error.code));
      return sCode ? this.getTextOr("error" + sCode, sMessage) : sMessage;
    },

    /** Show an OData / backend error. */
    showError: function (oError) {
      if (oError && (oError.canceled || oError.status === 401)) {
        return; // a lost session leads to the login
      }
      MessageBox.error(this.errorText(oError), { styleClass: this.densityClass() });
    },

    densityClass: function () {
      return preferences.densityClass(this.getModel("ui").getProperty("/preferences/density"));
    },

    /** Load a fragment once; resolves with its control. */
    loadOnce: function (sName) {
      this._mFragments = this._mFragments || {};
      if (!this._mFragments[sName]) {
        this._mFragments[sName] = Fragment.load({
          id: this.getView().getId(),
          name: "uim.kyma.fragment." + sName,
          controller: this
        }).then(function (oControl) {
          this.getView().addDependent(oControl);
          return oControl;
        }.bind(this));
      }
      return this._mFragments[sName];
    },

    openDialog: function (sName) {
      return this.loadOnce(sName).then(function (oDialog) {
        oDialog.open();
        return oDialog;
      });
    },

    /** Close the dialog a button belongs to. */
    onCloseDialog: function (oEvent) {
      var oControl = oEvent.getSource();
      while (oControl && !oControl.isA("sap.m.Dialog")) {
        oControl = oControl.getParent();
      }
      if (oControl) {
        oControl.close();
      }
    },

    /** Show a resource, user, role or tenant (search hit, notification). */
    openTarget: function (sType, sId, sName) {
      var oTarget = catalog[sType];
      if (!oTarget) {
        return;
      }
      if (oTarget.console) {
        var sConsole = this.getModel("session").getProperty("/consolePath");
        if (sConsole) {
          window.location.assign(sConsole + "/" + oTarget.console + "/" + encodeURIComponent(sId));
        }
      } else if (oTarget.admin) {
        this.getRouter().navTo("administration", { section: oTarget.admin });
      } else if (sType === "environment") {
        this.getRouter().navTo("environment", { id: encodeURIComponent(sId) });
      } else {
        this.getRouter().navTo("main", { tab: oTarget.tab, "?query": { name: sName } });
      }
    },

    /** Invoke an unbound OData action with parameters; resolves with the returned object. */
    invokeAction: function (sAction, mParameters) {
      var oOperation = this.getModel().bindContext("/" + sAction + "(...)");
      Object.keys(mParameters || {}).forEach(function (sName) {
        oOperation.setParameter(sName, mParameters[sName]);
      });
      return oOperation.execute().then(function () {
        return oOperation.getBoundContext().getObject();
      });
    },

    /** Refresh the KPI header (Statistics singleton). */
    refreshStatistics: function () {
      var oHeader = this.byId("kpiHeader");
      var oBinding = oHeader && oHeader.getElementBinding();
      if (oBinding) {
        oBinding.refresh();
      }
    }
  });
});
