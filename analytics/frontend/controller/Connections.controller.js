sap.ui.define([
  "uim/analytics/controller/ListController"
], function (ListController) {
  "use strict";

  /** The data connections: type, mode, source system, address and the result of the last check. */
  return ListController.extend("uim.analytics.controller.Connections", {
    SET: "Connections",

    /** Check the selected connection (CheckConnection). */
    onCheck: function () {
      var context = this.selected("table");
      if (context) {
        this.checkConnection(context.getProperty("id"));
      }
    },

    /** The assets of the selected connection (the asset list filtered by it). */
    onShowAssets: function () {
      var context = this.selected("table");
      if (context) {
        this.showList("assets", { connectionId: context.getProperty("id") });
      }
    }
  });
});
