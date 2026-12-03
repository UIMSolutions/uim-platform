sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The responsibilities (maintain: Configure): contexts per business
   * object type, their rules (direct assignment, business rule, team based,
   * hierarchical) and definitions (global, regional or site scope with a
   * validity). Rules and definitions can be filtered by context.
   */
  return BaseController.extend("uim.responsibility.controller.Responsibilities", {
    onInit: function () {
      this.attachPage("responsibilities", "navResponsibilities", "contexts", function () {
        var binding = this.byId("contextsTable").getBinding("items");
        if (binding.isSuspended()) {
          binding.resume();
        }
        this.onContextFilter();
      });
    },

    onContextFilter: function () {
      var filters = this.eqFilters({ contextId: this.getModel("view").getProperty("/context") });
      this.applyFilters("rulesTable", filters);
      this.applyFilters("definitionsTable", filters);
    },

    /** Row press or button: the rules of the context. */
    onShowRules: function (event) {
      var item = event.getParameter("listItem");
      var row = item ? item.getBindingContext().getObject() : this.selectedObject("contextsTable");
      if (row) {
        this.getModel("view").setProperty("/context", row.id);
        this.getRouter().navTo("responsibilities", { tab: "rules" });
      }
    },

    /** Try the context in the determination (simulation). */
    onDetermineContext: function () {
      var row = this.selectedObject("contextsTable");
      if (row) {
        var view = this.getModel("view");
        view.setProperty("/determination/contextId", row.id);
        view.setProperty("/determination/objectType", "");
        view.setProperty("/determination/result", null);
        this.getRouter().navTo("determination", { tab: "determine" });
      }
    },

    /** New rules and definitions belong to the context of the filter. */
    dialogPrefill: function (key) {
      var context = this.getModel("view").getProperty("/context");
      return (key === "rule" || key === "definition") && context ? { contextId: context } : {};
    }
  });
});
