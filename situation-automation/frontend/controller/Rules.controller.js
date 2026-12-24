sap.ui.define([
  "uim/situationautomation/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The automation rules of all templates in the order they are evaluated
   * (priority): filters (state, template, action), full-text search, create,
   * edit, activate, deactivate and delete (Manage). The active rules count
   * against the plan's quota. A row opens the rules of its template.
   */
  return BaseController.extend("uim.situationautomation.controller.Rules", {
    onInit: function () {
      this.attachPage("rules", "navRules", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("rulesTable", this.eqFilters({
        status: view.getProperty("/ruleStatus"),
        situationTemplateId: view.getProperty("/ruleTemplate"),
        actionId: view.getProperty("/ruleAction")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ ruleStatus: "", ruleTemplate: "", ruleAction: "" }, this.onFilter);
    },

    /** Activate or deactivate the selected rule (customData: status) with a PATCH of its state. */
    onRuleActive: function (event) {
      var status = event.getSource().data("status");
      var row = this.selectedObject("rulesTable");
      if (!row) {
        return;
      }
      if (row.status === status) {
        this.toast("ruleAlready", [row.name, this.enumText(status)]);
        return;
      }
      this.setBusy(true);
      this.patchEntity("AutomationRules", row.id, { status: status }).then(function () {
        this.toast(status === "active" ? "ruleActivated" : "ruleDeactivated", [row.name]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onOpenRule: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("template", { id: row.situationTemplateId, tab: "rules" });
    }
  });
});
