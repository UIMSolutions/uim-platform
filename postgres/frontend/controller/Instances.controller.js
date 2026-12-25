sap.ui.define([
  "uim/postgres/controller/ListController"
], function (ListController) {
  "use strict";

  /**
   * The PostgreSQL instances of the tenant. A row opens the instance with
   * everything that belongs to it.
   */
  return ListController.extend("uim.postgres.controller.Instances", {
    route: "instances",

    onOpenInstance: function (event) {
      this.getRouter().navTo("instance", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    }
  });
});
