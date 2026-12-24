sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The databases of all accounts: drop and restore within the retention.
   */
  return ListController.extend("uim.snowflake.controller.Databases", {
    route: "databases"
  });
});
