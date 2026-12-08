sap.ui.define([
  "uim/featureflags/controller/BaseController",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, Filter, FilterOperator) {
  "use strict";

  /**
   * Flags of all instances: filters (instance, state, type, temporary,
   * expired, unused), the on/off switch (Toggle), create, edit, copy,
   * archive and delete (Configure). A row opens the flag with its rules.
   */
  return BaseController.extend("uim.featureflags.controller.Flags", {
    onInit: function () {
      this.attachPage("flags", "navFlags", "", function () {
        this.onFilter();
      });
    },

    /** The filters of the toolbar; "unused": enabled, but never evaluated (as the KPI counts). */
    onFilter: function () {
      var view = this.getModel("view");
      var filters = this.eqFilters({
        instanceId: view.getProperty("/flagInstance"),
        state: view.getProperty("/flagState"),
        type: view.getProperty("/flagType")
      });
      switch (view.getProperty("/flagSpecial")) {
      case "temporary":
        filters.push(new Filter("temporary", FilterOperator.EQ, true));
        filters.push(new Filter("state", FilterOperator.NE, "archived"));
        break;
      case "expired":
        filters.push(new Filter("expired", FilterOperator.EQ, true));
        break;
      case "unused":
        filters.push(new Filter("state", FilterOperator.EQ, "enabled"));
        filters.push(new Filter("evaluationCount", FilterOperator.EQ, 0));
        break;
      default:
        break;
      }
      this.applyFilters("flagsTable", filters);
    },

    onClearFilter: function () {
      this.resetFilters({ flagInstance: "", flagState: "", flagType: "", flagSpecial: "" }, this.onFilter);
    },

    /** New flags go to the instance of the filter. */
    dialogPrefill: function (key) {
      return key === "flag" ? { instanceId: this.getModel("view").getProperty("/flagInstance") } : {};
    },

    onOpenFlag: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getRouter().navTo("flag", { id: row.id });
    },

    /** The switch of a row: enable or disable (the switch shows the server state again on failure). */
    onToggle: function (event) {
      var source = event.getSource();
      var context = source.getBindingContext();
      var flag = context.getObject();
      this.setFlagState(flag, event.getParameter("state") ? "enabled" : "disabled").catch(function () {
        source.setState(!!flag.enabled);
      });
    },

    onCopy: function () {
      var row = this.selectedObject("flagsTable");
      if (row) {
        this.openCopy(row);
      }
    },

    /** Archive, or restore an archived flag (it comes back disabled). */
    onArchive: function () {
      var row = this.selectedObject("flagsTable");
      if (row) {
        this.changeFlagState(row, row.state === "archived" ? "restore" : "archived");
      }
    }
  });
});
