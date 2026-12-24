sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * The MTA archives of the tenant: upload the facts of an archive (the
   * descriptor supplies id, version, modules and dependencies), deploy it
   * (Deploy) or delete it (Manage; not while a solution uses it).
   */
  return BaseController.extend("uim.solutionlifecycle.controller.Archives", {
    onInit: function () {
      this.attachPage("archives", "navArchives", "", function () {
        this.resumeTables(["archivesTable"]);
      });
    },

    onDeploySelected: function () {
      var row = this.selectedObject("archivesTable");
      if (row) {
        this.openDeploy(row);
      }
    },

    /** The deployment descriptor of the selected archive. */
    onDescriptor: function () {
      var context = this.selected("archivesTable");
      if (!context) {
        return;
      }
      context.requestProperty("descriptor").then(function (text) {
        MessageBox.show(this.formatter.prettyJson(text) || this.text("noDescriptor"), {
          title: this.text("descriptorOf", [this.rowName(context.getObject())]), contentWidth: "40rem", styleClass: "plPreBox"
        });
      }.bind(this), this.showError.bind(this));
    }
  });
});
