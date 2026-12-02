sap.ui.define([
  "uim/responsibility/controller/BasePage"
], function (BasePage) {
  "use strict";

  /**
   * Compute: clusters (maintain: Manage; start, terminate, restart, resize:
   * the owner with Develop or Operate) and SQL warehouses (maintain: Manage;
   * start / stop: Operate).
   */
  return BasePage.extend("uim.responsibility.controller.Compute", {
    tables: ["clustersTable", "warehousesTable"],

    onInit: function () {
      this.initPage("compute", "navCompute", "clusters");
    },

    actionPrefill: function (dialog, row) {
      return { id: row.id, name: row.name, numWorkers: row.numWorkers };
    }
  });
});
