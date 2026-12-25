sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The applications bound to the instances: connection data, expiry, revoke.
   */
  return ListController.extend("uim.postgres.controller.Bindings", {
    route: "bindings"
  });
});
