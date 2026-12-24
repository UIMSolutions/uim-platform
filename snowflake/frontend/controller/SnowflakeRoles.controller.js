sap.ui.define([
  "uim/snowflake/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The roles inside the Snowflake accounts with their privileges (not the
   * roles of this service: Administration).
   */
  return ListController.extend("uim.snowflake.controller.SnowflakeRoles", {
    route: "snowflakeRoles"
  });
});
