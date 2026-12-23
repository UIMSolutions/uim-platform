sap.ui.define([
  "uim/analytics/controller/ListController"
], function (ListController) {
  "use strict";

  /** The stories, dashboards, models, planning views and datasets with their publication lifecycle. */
  return ListController.extend("uim.analytics.controller.Assets", {
    SET: "Assets",

    /** A lifecycle button of the toolbar (customData action: publish, unpublish, archive, restore). */
    onAssetAction: function (event) {
      var context = this.selected("table");
      if (context) {
        this.assetAction(event.getSource().data("action"), context.getProperty("id"));
      }
    },

    /** Copy the selected asset as a new draft. */
    onCopy: function () {
      var context = this.selected("table");
      if (context) {
        this.copyAsset(context.getProperty("id"), context.getProperty("name"));
      }
    }
  });
});
