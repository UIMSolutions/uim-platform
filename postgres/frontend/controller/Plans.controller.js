sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The service plans: the limits of the instances.
   */
  return ListController.extend("uim.postgres.controller.Plans", {
    route: "plans"
  });
});
