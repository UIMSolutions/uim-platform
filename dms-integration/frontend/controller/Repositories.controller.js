sap.ui.define([
  "uim/dms/controller/ListController"
], function (ListController) {
  "use strict";

  /** The content repositories: managed by the service or connected through CMIS, with their checks and usage. */
  return ListController.extend("uim.dms.controller.Repositories", {
    SET: "Repositories",

    /** Check the selected repository (CheckRepository). */
    onCheck: function () {
      var context = this.selected("table");
      if (context) {
        this.checkRepository(context.getProperty("id"));
      }
    },

    /** The documents of the selected repository (the document list filtered by it). */
    onShowDocuments: function () {
      var context = this.selected("table");
      if (context) {
        this.showList("documents", { repositoryId: context.getProperty("id") });
      }
    },

    /** The folders of the selected repository. */
    onShowFolders: function () {
      var context = this.selected("table");
      if (context) {
        this.showList("folders", { repositoryId: context.getProperty("id") });
      }
    }
  });
});
