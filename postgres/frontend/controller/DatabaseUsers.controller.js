sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The users inside the instances (not those of this application).
   */
  return ListController.extend("uim.postgres.controller.DatabaseUsers", {
    route: "databaseUsers"
  });
});
