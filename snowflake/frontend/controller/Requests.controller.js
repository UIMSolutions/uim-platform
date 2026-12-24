sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * Requests for new accounts: request and cancel (Operate), process,
   * complete (creates the account) or reject (Manage).
   */
  return ListController.extend("uim.snowflake.controller.Requests", {
    route: "requests"
  });
});
