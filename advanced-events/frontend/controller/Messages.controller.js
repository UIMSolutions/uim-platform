sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The messages (one copy per queue or subscription), newest first: publish, acknowledge, return, delete. */
  return ListController.extend("uim.eventmesh.controller.Messages", {
    SET: "EventMessages",

    onAcknowledge: function () {
      var row = this.selectedObject("table");
      if (row) {
        this.settle("AcknowledgeMessage", row.id, "acknowledged");
      }
    },

    onReject: function () {
      var row = this.selectedObject("table");
      if (row) {
        this.settle("RejectMessage", row.id, "returned");
      }
    }
  });
});
