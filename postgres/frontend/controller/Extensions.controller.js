sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The extensions of all instances: switch on and off (Operate).
   */
  return ListController.extend("uim.postgres.controller.Extensions", {
    route: "extensions"
  });
});
