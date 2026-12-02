sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Workspaces: maintain, start / stop (Manage; stopping terminates the compute), show their compute. */
  return BaseController.extend("uim.responsibility.controller.Workspaces", {
    onInit: function () {
      this.attachPage("workspaces", "navWorkspaces", "");
    },

    /** Row press or button: the clusters of the workspace. */
    onShowCompute: function (event) {
      var item = event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("workspacesTable");
      if (row) {
        this.getModel("view").setProperty("/workspace", row.id);
        this.getRouter().navTo("compute", { tab: "clusters" });
      }
    }
  });
});
