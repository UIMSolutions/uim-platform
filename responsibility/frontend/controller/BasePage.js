sap.ui.define([
  "uim/responsibility/controller/BaseController"
], function (BaseController) {
  "use strict";

  /**
   * A page with tables of workspace objects: the workspace filter of the
   * toolbar (view>/workspace) applies to every table of the page; the
   * tables are bound suspended and resumed with the filter.
   */
  return BaseController.extend("uim.responsibility.controller.BasePage", {
    /** Ids of the tables filtered by workspace (override). */
    tables: [],

    /** Further EQ filters of a table (override): {property: value}. */
    extraFilters: function () {
      return {};
    },

    initPage: function (route, titleKey, defaultTab) {
      this.attachPage(route, titleKey, defaultTab, function () {
        this.onWorkspaceFilter();
      });
    },

    onWorkspaceFilter: function () {
      var workspace = this.getModel("view").getProperty("/workspace");
      this.tables.forEach(function (id) {
        var values = Object.assign({ workspaceId: workspace }, this.extraFilters(id));
        this.applyFilters(id, this.eqFilters(values));
      }.bind(this));
    },

    /** New objects belong to the selected workspace. */
    dialogPrefill: function () {
      var workspace = this.getModel("view").getProperty("/workspace");
      return workspace ? { workspaceId: workspace } : {};
    }
  });
});
