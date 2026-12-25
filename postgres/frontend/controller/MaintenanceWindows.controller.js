sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The weekly maintenance of the instances: begin and complete (Operate).
   */
  return ListController.extend("uim.postgres.controller.MaintenanceWindows", {
    route: "maintenanceWindows"
  });
});
