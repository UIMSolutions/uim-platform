sap.ui.define([
  "uim/responsibility/controller/BasePage",
  "sap/m/MessageBox"
], function (BasePage, MessageBox) {
  "use strict";

  /** Notebooks: maintain the own notebooks (Develop; others': Manage), show the source. */
  return BasePage.extend("uim.responsibility.controller.Notebooks", {
    tables: ["notebooksTable"],

    onInit: function () {
      this.initPage("notebooks", "navNotebooks", "");
    },

    /** Row press: the source of the notebook (read only). */
    onShowSource: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      MessageBox.show(row.content || this.text("emptyNotebook"), {
        title: row.path + " · " + this.formatter.enumText.call(this, row.language) + " · " + this.text("revision") + " "
          + row.revision,
        contentWidth: "44rem",
        styleClass: "rspCode"
      });
    }
  });
});
