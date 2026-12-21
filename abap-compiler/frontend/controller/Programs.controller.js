sap.ui.define([
  "uim/abap/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The ABAP programs of the tenant: filters (type, compile state,
   * package), full-text search (names, titles and the source), create,
   * edit and delete (Develop), compile (Compile) and download. A row opens
   * the program with its source editor.
   */
  return BaseController.extend("uim.abap.controller.Programs", {
    onInit: function () {
      this.attachPage("programs", "navPrograms", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("programsTable", this.eqFilters({
        programType: view.getProperty("/progType"),
        compileState: view.getProperty("/progState"),
        packageName: (view.getProperty("/progPackage") || "").trim().toUpperCase()
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ progType: "", progState: "", progPackage: "" }, this.onFilter);
    },

    onOpenProgram: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("program", { id: row.id });
    }
  });
});
