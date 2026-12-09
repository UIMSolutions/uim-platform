sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * Risk acceptances: a finding stays accepted until the exception expires
   * or is revoked. Requested with a justification (Remediate), approved or
   * rejected by someone else (Configure, four eyes); open requests can be
   * changed or withdrawn by Remediate. A row opens the application.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.Exceptions", {
    onInit: function () {
      this.attachPage("exceptions", "navExceptions", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      this.applyFilters("exceptionsTable", this.eqFilters({ status: this.getModel("view").getProperty("/exceptionStatus") }));
    },

    /** Justification and expiry of a request (decided ones: Configure only, checked by the backend). */
    onEditException: function () {
      var row = this.selectedObject("exceptionsTable");
      if (row) {
        this.editRow("exception", row, {});
        this.getModel("view").setProperty("/form/exception/number", [row.advisoryId, row.applicationName].join(" · "));
      }
    },

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.applicationId, tab: "findings" });
    }
  });
});
