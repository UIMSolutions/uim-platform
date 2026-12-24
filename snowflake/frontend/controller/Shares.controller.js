sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The data product shares of all accounts: synchronize (Operate), revoke.
   */
  return ListController.extend("uim.snowflake.controller.Shares", {
    route: "shares"
  });
});
