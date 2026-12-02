sap.ui.define([
  "uim/responsibility/controller/BasePage"
], function (BasePage) {
  "use strict";

  /** Data: Unity Catalog tables (Develop; others': Manage) and SAP BDC data products (Manage; sync: Operate). */
  return BasePage.extend("uim.responsibility.controller.Data", {
    tables: ["tablesTable", "dataProductsTable"],

    onInit: function () {
      this.initPage("data", "navData", "tables");
    }
  });
});
