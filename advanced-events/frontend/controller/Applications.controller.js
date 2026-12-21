sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The publishing and subscribing applications with the topics they may use. */
  return ListController.extend("uim.eventmesh.controller.Applications", {
    SET: "EventApplications"
  });
});
