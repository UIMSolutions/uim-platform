sap.ui.define([
  "uim/situationautomation/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * The situations of all templates: filters (state, severity, template,
   * resolution, overdue, mine), full-text search and processing (Process):
   * raise, edit, assign, resolve (optionally by running an action),
   * escalate, dismiss, change the state, apply the rules again. Delete
   * needs Manage. A row opens the situations of its template.
   */
  return BaseController.extend("uim.situationautomation.controller.Situations", {
    onInit: function () {
      this.attachPage("situations", "navSituations", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        status: view.getProperty("/sitStatus"),
        severity: view.getProperty("/sitSeverity"),
        situationTemplateId: view.getProperty("/sitTemplate"),
        resolution: view.getProperty("/sitResolution")
      });
      if (view.getProperty("/sitOverdue") === "true") {
        filters.push(new Filter("overdue", FilterOperator.EQ, true));
      }
      var assigned = view.getProperty("/sitAssigned");
      if (assigned === "me") {
        filters.push(new Filter("assignedTo", FilterOperator.EQ, this.getModel("session").getProperty("/user")));
      } else if (assigned === "none") {
        filters.push(new Filter("assignedTo", FilterOperator.EQ, ""));
        filters.push(new Filter("status", FilterOperator.NE, "resolved"));
        filters.push(new Filter("status", FilterOperator.NE, "dismissed"));
      }
      this.applyFilters("situationsTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ sitStatus: "", sitSeverity: "", sitTemplate: "", sitAssigned: "", sitResolution: "", sitOverdue: "" },
        this.onFilter);
    },

    onOverdueToggle: function (event) {
      this.getModel("view").setProperty("/sitOverdue", event.getParameter("pressed") ? "true" : "");
      this.onFilter();
    },

    onMineToggle: function (event) {
      this.getModel("view").setProperty("/sitAssigned", event.getParameter("pressed") ? "me" : "");
      this.onFilter();
    },

    /** "Resolution: none" reads badly in a filter; the texts of the resolution types have their own keys. */
    resolutionText: function (value) {
      return value ? this.text("resolution_" + value) : "";
    },

    /** "Automatic · Shift small delays → Update delivery date" or "Manual by paula.processor". */
    resolutionDetails: function (resolution, actionName, ruleName, resolvedBy) {
      if (!resolution || resolution === "none") {
        return "";
      }
      var parts = [this.resolutionText(resolution)];
      if (ruleName || actionName) {
        parts.push([ruleName, actionName].filter(Boolean).join(" → "));
      }
      if (resolvedBy) {
        parts.push(resolvedBy);
      }
      return parts.join(" · ");
    },

    /** Edit: only while the situation is open (closed ones are read-only). */
    onEditSituation: function () {
      var context = this.selected("situationsTable");
      if (context && this.checkOpen(context.getObject())) {
        this.editEntity("situation", context.getPath());
      }
    },

    onOpenSituation: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("template", { id: row.situationTemplateId, tab: "situations" });
    }
  });
});
