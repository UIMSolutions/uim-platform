sap.ui.define([
  "uim/alertnotification/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** The shell: ShellBar (menu, home, back, language, user menu) and side navigation around the pages. */
  return BaseController.extend("uim.alertnotification.controller.App", {
    onInit: function () {
      this.getView().addStyleClass(this.getOwnerComponent().getModel("device").getProperty("/support/touch")
        ? "sapUiSizeCozy" : "sapUiSizeCompact");
    },

    onAvatarPressed: function (event) {
      this.onUserMenu(event);
    },

    onMenuPressed: function () {
      var page = this.byId("toolPage");
      page.setSideExpanded(!page.getSideExpanded());
    },

    onNavItemSelect: function (event) {
      this.getRouter().navTo(event.getParameter("item").getKey());
    }
  });
});
