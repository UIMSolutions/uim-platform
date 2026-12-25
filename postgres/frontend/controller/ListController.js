sap.ui.define([
  "uim/postgres/controller/BaseController",
  "uim/postgres/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * A list page (abstract): the route names the resource in models.RESOURCES
   * with its table and filters. The toolbar actions of the tables are in the
   * BaseController: the instance page shows the same tables in its tabs.
   */
  return BaseController.extend("uim.postgres.controller.ListController", {
    /** Key of models.RESOURCES and name of the route (set by the pages). */
    route: "",

    onInit: function () {
      var title = "nav" + this.route[0].toUpperCase() + this.route.substring(1);
      this.attachPage(this.route, title, "", function () {
        this.getModel("view").setProperty("/instanceId", "");
        this.onFilter();
        if ("instanceId" in models.RESOURCES[this.route].filters) {
          this.loadInstanceChoices();
        }
        if ("planId" in models.RESOURCES[this.route].filters) {
          this.loadPlanChoices();
        }
      });
      this.getOwnerComponent().getEventBus().subscribe("lists", "filter", function (channel, event, data) {
        if (data.route === this.route) {
          this.onFilter();
        }
      }, this);
    },

    onFilter: function () {
      this.applyFilters(models.RESOURCES[this.route].table,
        this.eqFilters(this.getModel("view").getProperty("/filters/" + this.route)));
    },

    onClearFilter: function () {
      this.getModel("view").setProperty("/filters/" + this.route, models.emptyFilters()[this.route]);
      this.onFilter();
    },

    /** A toggle button sets or clears one filter (customData: filter, value). */
    onToggleFilter: function (event) {
      var source = event.getSource();
      this.getModel("view").setProperty("/filters/" + this.route + "/" + source.data("filter"),
        event.getParameter("pressed") ? source.data("value") : "");
      this.onFilter();
    }
  });
});
