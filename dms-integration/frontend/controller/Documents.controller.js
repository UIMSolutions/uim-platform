sap.ui.define([
  "uim/dms/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The documents: content with versions (check-out, check-in, upload,
   * download), the lifecycle (draft, active, obsolete, archived) and
   * confidentiality.
   */
  return ListController.extend("uim.dms.controller.Documents", {
    SET: "Documents",

    /** A button of the toolbar (customData action: checkout, cancel, checkin, upload, download, activate …). */
    onDocumentAction: function (event) {
      var context = this.selected("table");
      if (context) {
        this.documentAction(event.getSource().data("action"), context.getProperty("id"), context.getProperty("name"));
      }
    },

    /** A permission on the selected document. */
    onGrant: function () {
      var context = this.selected("table");
      if (context) {
        this.openDialog("permission", { target: "document", repositoryId: context.getProperty("repositoryId"),
          documentId: context.getProperty("id") });
      }
    },

    /** Another repository: the folder filter no longer applies. */
    onRepositoryFilter: function () {
      this.getModel("view").setProperty("/filters/documents/folderId", "");
      this.onFilter();
    }
  });
});
