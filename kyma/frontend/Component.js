sap.ui.define([
  "sap/ui/core/UIComponent",
  "sap/ui/model/json/JSONModel",
  "uim/kyma/model/api",
  "uim/kyma/model/models",
  "uim/kyma/model/preferences"
], function (UIComponent, JSONModel, api, models, preferences) {
  "use strict";

  return UIComponent.extend("uim.kyma.Component", {
    metadata: {
      manifest: "json",
      interfaces: ["sap.ui.core.IAsyncContentCreation"]
    },

    init: function () {
      var oPreferences = preferences.load();
      preferences.apply(oPreferences);
      UIComponent.prototype.init.apply(this, arguments);
      this.setModel(models.createDeviceModel(), "device");
      this.setModel(models.createViewStateModel(oPreferences), "ui");
      this.setModel(new JSONModel(models.describeSession({ authenticated: false })), "session");

      api.onUnauthorized(this.endSession.bind(this));
      this.getModel().attachDataReceived(function (oEvent) {
        var oError = oEvent.getParameter("error");
        if (oError && oError.status === 401) {
          this.endSession();
        }
      }, this);
    },

    /** Read the session of this browser; resolves with the session model data. */
    loadSession: function () {
      return api.get("session").then(this.setSession.bind(this));
    },

    setSession: function (oSession) {
      var oData = models.describeSession(oSession);
      this.getModel("session").setData(oData);
      if (oData.authenticated && oData.builtIn) { // the account wins over the browser
        this.setPreferences({ language: oData.user.language, theme: oData.user.theme, density: oData.user.density });
      }
      return oData;
    },

    /** Change and remember preferences ({language, theme, density, pollSeconds}, all optional). */
    setPreferences: function (oChanges) {
      var oModel = this.getModel("ui");
      var oPreferences = Object.assign({}, oModel.getProperty("/preferences"), oChanges);
      oModel.setProperty("/preferences", oPreferences);
      preferences.save(oPreferences);
      preferences.apply(oPreferences);
      return oPreferences;
    },

    /** Start routing: only now views are created and business data is requested. */
    startRouting: function () {
      if (!this._bRouting) {
        this._bRouting = true;
        this.getRouter().initialize();
      }
    },

    /** Back to the login. A reload makes sure that no data of the user stays in memory. */
    endSession: function () {
      if (this._bRouting && !this._bEnding) {
        this._bEnding = true;
        window.location.reload();
      }
    }
  });
});
