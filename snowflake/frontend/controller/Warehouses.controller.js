sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The warehouses of all accounts: start and suspend (Operate), size and
   * auto suspend (Manage).
   */
  return ListController.extend("uim.snowflake.controller.Warehouses", {
    route: "warehouses"
  });
});
