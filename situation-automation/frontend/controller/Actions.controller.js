sap.ui.define([
  "uim/situationautomation/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * The actions that resolve situations (e-mail, API call, webhook,
   * workflow …): filters (type, state), full-text search, create, edit and
   * delete (Manage; refused while rules use the action). Rules run them
   * automatically, processors when they resolve a situation. A row opens
   * the rules that use the action.
   */
  return BaseController.extend("uim.situationautomation.controller.Actions", {
    onInit: function () {
      this.attachPage("actions", "navActions", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("actionsTable", this.eqFilters({
        actionType: view.getProperty("/actType"),
        status: view.getProperty("/actStatus")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ actType: "", actStatus: "" }, this.onFilter);
    },

    /** Show the parameters (JSON) of the selected action. */
    onParameters: function () {
      var row = this.selectedObject("actionsTable");
      if (row) {
        MessageBox.information(this.formatter.prettyJson(row.parameters) || this.text("noParameters"), {
          title: this.text("parametersOf", [row.name]), contentWidth: "32rem"
        });
      }
    },

    onOpenAction: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.showRules({ ruleAction: row.id });
    }
  });
});
