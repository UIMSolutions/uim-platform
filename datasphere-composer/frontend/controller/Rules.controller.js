sap.ui.define([
  "uim/datasphere/composer/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * The unification rules of the tenant, in the order of their priority:
   * deterministic (equal normalized values) or probabilistic (similarity of
   * at least the match threshold); unique and preventMerge rules refuse
   * merges of records whose identifiers differ. Maintenance needs Configure.
   */
  return BaseController.extend("uim.datasphere.composer.controller.Rules", {
    onInit: function () {
      this.attachPage("rules", "navRules", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("rulesTable", this.eqFilters({
        model: view.getProperty("/ruleModel"),
        active: this.boolFilter(view.getProperty("/ruleActive"))
      }));
    },

    onClearFilter: function () {
      this.resetFilters(this.FILTERS.rules, this.onFilter);
    },

    /** "Probabilistic ≥ 85 %" */
    modelText: function (model, threshold) {
      var text = this.enumText(model);
      return model === "probabilistic" ? text + " ≥ " + this.formatter.percentText(threshold) : text;
    },

    /** "Merges · Unique · Prevents merge" (the flags of a rule) */
    behaviourText: function (unique, trigger, prevent) {
      var parts = [];
      if (this.formatter.bool(trigger)) {
        parts.push(this.text("ruleTriggerMerge"));
      }
      if (this.formatter.bool(unique)) {
        parts.push(this.text("ruleUnique"));
      }
      if (this.formatter.bool(prevent)) {
        parts.push(this.text("rulePreventMerge"));
      }
      return parts.join(" · ");
    }
  });
});
