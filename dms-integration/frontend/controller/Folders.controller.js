sap.ui.define([
  "uim/dms/controller/ListController"
], function (ListController) {
  "use strict";

  /** The folder tree of the repositories: paths, types and the inheritance of permissions. */
  return ListController.extend("uim.dms.controller.Folders", {
    SET: "Folders",

    /** A sub folder of the selected folder. */
    onCreateSubFolder: function () {
      var context = this.selected("table");
      if (context) {
        this.openDialog("folder", { repositoryId: context.getProperty("repositoryId"),
          parentFolderId: context.getProperty("id") });
      }
    },

    /** The documents of the selected folder. */
    onShowDocuments: function () {
      var context = this.selected("table");
      if (context) {
        this.showList("documents", { repositoryId: context.getProperty("repositoryId"), folderId: context.getProperty("id") });
      }
    },

    /** A permission on the selected folder. */
    onGrant: function () {
      var context = this.selected("table");
      if (context) {
        this.openDialog("permission", { target: "folder", repositoryId: context.getProperty("repositoryId"),
          folderId: context.getProperty("id") });
      }
    }
  });
});
