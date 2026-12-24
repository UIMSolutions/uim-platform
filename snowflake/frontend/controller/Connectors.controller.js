sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The zero-copy connectors of all accounts to SAP Business Data Cloud:
   * enroll with a BDC tenant, revoke (their shares are revoked, too).
   */
  return ListController.extend("uim.snowflake.controller.Connectors", {
    route: "connectors"
  });
});
