sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  return {
    createDeviceModel: function () {
      var oModel = new JSONModel(Device);
      oModel.setDefaultBindingMode("OneWay");
      return oModel;
    },

    /** Client-side view state: selected tab, busy flag, dialogs and the shell. */
    createViewStateModel: function (oPreferences) {
      return new JSONModel({
        busy: false,
        logo: sap.ui.require.toUrl("uim/kyma/img/logo.svg"),
        selectedTab: "overview",
        create: { title: "", set: "", fields: [] },
        preferences: oPreferences,
        login: { tenant: "", userName: "", password: "", error: "", busy: false },
        notifications: { items: [], unread: 0 },
        search: { hits: [], term: "" }
      });
    },

    /** The session as the views need it. */
    describeSession: function (oSession) {
      var aScopes = oSession.scopes || [];
      var has = function (sScope) { return aScopes.indexOf(sScope) >= 0; };
      var oUser = oSession.user || {};
      var bBuiltIn = oSession.mode === "jwt";
      return Object.assign({}, oSession, {
        user: oUser,
        builtIn: bBuiltIn,
        canLogout: oSession.mode !== "open",
        initials: (oUser.displayName || oUser.id || "?").trim().split(/[ .@_-]+/).filter(Boolean).slice(0, 2)
          .map(function (s) { return s.charAt(0).toUpperCase(); }).join(""),
        canDevelop: has("KymaDeveloper"),
        canAdmin: has("KymaAdmin"),
        canMaintainUsers: bBuiltIn && has("KymaUserAdmin"),
        canMaintainTenants: has("KymaTenantAdmin"),
        canAdministrate: (bBuiltIn && has("KymaUserAdmin")) || has("KymaTenantAdmin")
      });
    }
  };
});
