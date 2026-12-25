sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/model/BindingMode",
  "sap/ui/model/odata/v4/ODataModel",
  "sap/ui/Device",
  "uim/agentry/model/api"
], function (JSONModel, BindingMode, ODataModel, Device, api) {
  "use strict";

  /** Two letters for the avatar: "Ada Lovelace" → "AL". */
  function initials(sName) {
    var aParts = String(sName || "").trim().split(/\s+/).filter(Boolean);
    if (!aParts.length) {
      return "";
    }
    return (aParts[0].charAt(0) + (aParts.length > 1 ? aParts[aParts.length - 1].charAt(0) : "")).toUpperCase();
  }

  return {
    initials: initials,

    createDeviceModel: function () {
      var oModel = new JSONModel(Device);
      oModel.setDefaultBindingMode(BindingMode.OneWay);
      return oModel;
    },

    /** State of the shell and the pages. */
    createViewStateModel: function () {
      return new JSONModel({
        busy: false,
        navKey: "overview",
        navigation: [],
        notifications: { unread: 0, items: [], error: "" },
        search: []
      });
    },

    /** The logged on user, see /auth/me. */
    createSessionModel: function () {
      return new JSONModel(this.sessionOf(null, {}));
    },

    sessionOf: function (oUser, oConfig) {
      var o = oUser || {};
      return {
        active: !!oUser,
        user: o.id || "",
        displayName: o.displayName || o.id || "",
        initials: initials(o.displayName || o.id),
        email: o.email || "",
        language: o.language || "",
        tenant: o.tenant || "",
        roles: o.roles || [],
        scopes: o.scopes || [],
        isProvider: !!o.isProvider,
        mustChangePassword: !!o.mustChangePassword,
        mode: oConfig.mode || "",
        localLogin: oConfig.mode === "jwt",
        defaultTenant: oConfig.defaultTenant || "default",
        minPasswordLength: oConfig.minPasswordLength || 10
      };
    },

    /** Created after the login, because every request needs the session token. */
    createServiceModel: function () {
      var sToken = api.getToken();
      return new ODataModel({
        serviceUrl: api.serviceUrl,
        operationMode: "Server",
        autoExpandSelect: true,
        groupId: "$direct",
        updateGroupId: "$direct",
        earlyRequests: false,
        httpHeaders: sToken ? { Authorization: "Bearer " + sToken } : {}
      });
    }
  };
});
