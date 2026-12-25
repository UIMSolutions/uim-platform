sap.ui.define([
  "sap/ui/core/UIComponent",
  "uim/agentry/model/models",
  "uim/agentry/model/settings",
  "uim/agentry/model/api"
], function (UIComponent, models, settings, api) {
  "use strict";

  return UIComponent.extend("uim.agentry.Component", {
    metadata: {
      manifest: "json",
      interfaces: ["sap.ui.core.IAsyncContentCreation"]
    },

    init: function () {
      UIComponent.prototype.init.apply(this, arguments);
      this.setModel(models.createDeviceModel(), "device");
      this.setModel(models.createViewStateModel(), "ui");
      this.setModel(models.createSessionModel(), "session");
      this._oConfig = {};
      settings.apply(settings.load());
    },

    getText: function (sKey, aArgs, bOptional) {
      return this.getModel("i18n").getResourceBundle().getText(sKey, aArgs, !!bOptional);
    },

    /** Mode of the server and, if there is one, the current session. */
    loadSession: function () {
      return api.get("auth/config").then(function (oConfig) {
        this._oConfig = oConfig;
        api.setBehindApprouter(oConfig.mode === "xsuaa");
        if (oConfig.loginRequired && !api.getToken()) {
          return null;
        }
        return api.get("auth/me").catch(function (oError) {
          if (oError.status === 401 && oConfig.loginRequired) {
            return null;
          }
          throw oError;
        });
      }.bind(this)).then(function (oUser) {
        this.setUser(oUser);
        return !!oUser;
      }.bind(this));
    },

    setUser: function (oUser) {
      this.getModel("session").setData(models.sessionOf(oUser, this._oConfig));
    },

    /** Start working: the service model and the router need a session. */
    startSession: function () {
      this.stopSession();
      this.setModel(models.createServiceModel());
      if (this._bRouting) {
        // show the current page again, now with the data of this user
        var oHashChanger = this.getRouter().getHashChanger();
        this.getRouter().parse(oHashChanger.getHash());
      } else {
        this._bRouting = true;
        this.getRouter().initialize();
      }
    },

    stopSession: function () {
      var oModel = this.getModel();
      if (oModel) {
        this.setModel(null);
        oModel.destroy();
      }
    }
  });
});
