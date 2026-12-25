sap.ui.define([], function () {
  "use strict";

  /**
   * Notifications of the server (kind, subject, detail) → list items in the
   * language of the user. Unknown kinds show their technical data.
   */
  var ICONS = {
    syncs: "sap-icon://synchronize", connections: "sap-icon://disconnected", transactions: "sap-icon://activity-items",
    pushMessages: "sap-icon://ui-notifications", deployments: "sap-icon://shipping-status", versions: "sap-icon://product",
    definitions: "sap-icon://document-text", devices: "sap-icon://iphone-2", users: "sap-icon://employee", tenants: "sap-icon://building"
  };
  var PRIORITIES = { high: "High", medium: "Medium", low: "Low" };

  return {
    toItem: function (o, fnText) {
      var sSubject = o.subject;
      if (o.kind === "quotaReached") {
        sSubject = fnText("quota_" + o.subject, null, true) || o.subject;
      }
      return {
        id: o.id,
        title: fnText("notif_" + o.kind, [sSubject, o.detail], true) || o.kind + ": " + sSubject,
        description: o.kind === "quotaReached" ? "" : o.detail,
        icon: ICONS[o.targetType] || "sap-icon://bell",
        priority: PRIORITIES[o.priority] || "None",
        createdAt: o.createdAt,
        read: o.read,
        targetType: o.targetType,
        targetId: o.targetId
      };
    }
  };
});
