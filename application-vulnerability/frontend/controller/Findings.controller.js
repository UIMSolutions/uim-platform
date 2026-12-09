sap.ui.define([
  "uim/applicationvulnerability/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * Findings of all applications, the most severe first: filters
   * (application, severity, status, active / overdue / known exploited),
   * status changes, assignee and due date, exception requests (Remediate).
   * A row opens its application.
   */
  return BaseController.extend("uim.applicationvulnerability.controller.Findings", {
    onInit: function () {
      this.attachPage("findings", "navFindings", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        applicationId: view.getProperty("/findingApp"),
        severity: view.getProperty("/findingSeverity"),
        status: view.getProperty("/findingStatus")
      });
      switch (view.getProperty("/findingSpecial")) {
      case "active":
        filters.push(new Filter("active", FilterOperator.EQ, true));
        break;
      case "overdue":
        filters.push(new Filter("overdue", FilterOperator.EQ, true));
        break;
      case "exploited":
        filters.push(new Filter("exploited", FilterOperator.EQ, true));
        filters.push(new Filter("active", FilterOperator.EQ, true));
        break;
      default:
        break;
      }
      this.applyFilters("findingsTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ findingApp: "", findingSeverity: "", findingStatus: "", findingSpecial: "active" }, this.onFilter);
    },

    onOpenApplication: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("application", { id: row.applicationId, tab: "findings" });
    }
  });
});
