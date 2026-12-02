sap.ui.define([
  "uim/responsibility/controller/BasePage"
], function (BasePage) {
  "use strict";

  /**
   * Machine learning: registered models (stage transitions; production and
   * archiving need Operate) and MLflow experiments.
   */
  return BasePage.extend("uim.responsibility.controller.MachineLearning", {
    tables: ["modelsTable", "experimentsTable"],

    onInit: function () {
      this.initPage("ml", "navMl", "models");
    },

    actionPrefill: function (dialog, row) {
      return { id: row.id, name: row.name, source: row.source || "" };
    }
  });
});
