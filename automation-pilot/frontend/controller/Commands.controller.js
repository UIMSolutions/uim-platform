sap.ui.define([
  "uim/automationpilot/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The commands of all catalogs: filters (catalog, origin, approval),
   * run (Execute), create, copy and delete (Design). A row opens the
   * command with its definition, executions, input sets, schedules and
   * triggers.
   */
  return BaseController.extend("uim.automationpilot.controller.Commands", {
    onInit: function () {
      this.attachPage("commands", "navCommands", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      var flag = function (v) { return v === "true" ? true : v === "false" ? false : ""; };
      this.applyFilters("commandsTable", this.eqFilters({
        catalogId: view.getProperty("/cmdCatalog"),
        builtIn: flag(view.getProperty("/cmdBuiltIn")),
        hasApproval: flag(view.getProperty("/cmdApproval"))
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ cmdCatalog: "", cmdBuiltIn: "", cmdApproval: "" }, this.onFilter);
    },

    onOpenCommand: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("command", { id: row.id });
    },

    /** A new command in the filtered catalog (if it is a custom one). */
    dialogPrefill: function (key) {
      return key === "command" ? { catalogId: this.getModel("view").getProperty("/cmdCatalog") } : {};
    },

    onCopySelected: function () {
      var row = this.selectedObject("commandsTable");
      if (row) {
        this.openCopy(row);
      }
    }
  });
});
