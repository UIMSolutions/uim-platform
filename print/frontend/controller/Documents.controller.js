sap.ui.define([
  "uim/print/controller/BaseController"
], function (BaseController) {
  "use strict";

  /** Documents: upload (Base64), download, change description / expiry, print. */
  return BaseController.extend("uim.print.controller.Documents", {
    onInit: function () {
      this.attachPage("documents", "navDocuments", "");
    },

    /** A new task for the selected document. */
    onPrintDocument: function () {
      var row = this.selectedObject("documentsTable");
      if (row) {
        this.openDialog("task", { documentId: row.id, jobName: row.fileName });
      }
    }
  });
});
