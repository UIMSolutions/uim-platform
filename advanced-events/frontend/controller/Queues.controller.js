sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The queues of the brokers with their open messages and spool; a row opens the page of the queue. */
  return ListController.extend("uim.eventmesh.controller.Queues", {
    SET: "Queues",

    onOpenRow: function (event) {
      this.getRouter().navTo("queue", { id: event.getParameter("listItem").getBindingContext().getProperty("id") });
    }
  });
});
