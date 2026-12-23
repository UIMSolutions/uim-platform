sap.ui.define([
  "uim/dms/controller/ListController"
], function (ListController) {
  "use strict";

  /** The access control entries on repositories, folders and documents (Manage). */
  return ListController.extend("uim.dms.controller.Permissions", {
    SET: "Permissions"
  });
});
