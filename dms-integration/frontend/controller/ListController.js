sap.ui.define([
  "uim/dms/controller/BaseController",
  "uim/dms/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * The list pages (repositories, folders, documents, permissions). A page names its entity set (SET) and its
   * table; filters live in the view model (/filters/<route>). A row opens
   * the details; "#/documents/<id>" opens them directly (search hits,
   * notifications, links).
   */
  return BaseController.extend("uim.dms.controller.ListController", {
    SET: "",

    onInit: function () {
      var entity = models.ENTITIES[this.SET];
      this._route = entity.route;
      this.attachPage(this._route, "nav_" + this._route, "", function (tab, args) {
        this.onFilter();
        if (args.id) {
          this.openDetails(this.SET, args.id);
        }
      });
    },

    onFilter: function () {
      this.applyFilters("table", this.eqFilters(this.getModel("view").getProperty("/filters/" + this._route)));
    },

    onClearFilter: function () {
      this.getModel("view").setProperty("/filters/" + this._route, models.emptyFilters()[this._route]);
      this.onFilter();
    },

    onOpenRow: function (event) {
      this.getRouter().navTo(this._route, { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    },

    /** The address of the list again; the filters stay. */
    onDetailsClosed: function () {
      if (this.getModel("view").getProperty("/page") === this._route) {
        this.getRouter().navTo(this._route, {}, true);
      }
    }
  });
});
