sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The backup policies: record a backup or its failure (Operate).
   */
  return ListController.extend("uim.postgres.controller.BackupPolicies", {
    route: "backupPolicies"
  });
});
