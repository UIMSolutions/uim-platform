sap.ui.define([
  "uim/automationpilot/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Catalogs group commands. Built-in catalogs (loaded by Configure) can be
   * run and copied, not changed; custom catalogs are maintained (Design),
   * exported and imported with their commands. A row opens its commands.
   */
  return BaseController.extend("uim.automationpilot.controller.Catalogs", {
    onInit: function () {
      this.attachPage("catalogs", "navCatalogs", "", function () {
        this.resumeTables(["catalogsTable"]);
      });
    },

    onOpenCatalog: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showCommands({ cmdCatalog: row.id });
    },

    onExportSelected: function () {
      var row = this.selectedObject("catalogsTable");
      if (row) {
        this.exportCatalog(row.id);
      }
    },

    onLoadBuiltIn: function () {
      this.invokeAction("LoadBuiltInCatalog", {}).then(function (r) {
        this.toast("builtInLoaded", [r.commands]);
      }.bind(this), this.showError.bind(this));
    }
  });
});
