sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The Snowflake accounts of the tenant: region, state, running warehouses
   * and their credits. A row opens the account with everything in it.
   */
  return ListController.extend("uim.snowflake.controller.Accounts", {
    route: "accounts",

    onOpenAccount: function (event) {
      this.getRouter().navTo("account", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    }
  });
});
