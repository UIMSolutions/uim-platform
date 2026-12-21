sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The subscriptions: which messages go to which queue. Those without a queue keep their messages themselves. */
  return ListController.extend("uim.eventmesh.controller.Subscriptions", {
    SET: "Subscriptions",

    /** Receive the next message of the selected subscription (without a queue) or of its queue. */
    onReceive: function () {
      var row = this.selectedObject("table");
      if (row) {
        this.receiveFrom(row.queueId ? { queueId: row.queueId } : { subscriptionId: row.id });
      }
    }
  });
});
