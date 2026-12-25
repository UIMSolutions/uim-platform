sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The engine settings of the instances.
   */
  return ListController.extend("uim.postgres.controller.Configurations", {
    route: "configurations"
  });
});
