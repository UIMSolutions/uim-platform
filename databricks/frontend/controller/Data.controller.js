sap.ui.define([
  "uim/databricks/controller/BasePage"
], function (BasePage) {
  "use strict";

  /** Data: Unity Catalog tables (Develop; others': Manage) and SAP BDC data products (Manage; sync: Operate). */
  return BasePage.extend("uim.databricks.controller.Data", {
    tables: ["tablesTable", "dataProductsTable"],

    onInit: function () {
      this.initPage("data", "navData", "tables");
    }
  });
});
